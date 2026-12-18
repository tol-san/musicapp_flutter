package com.ryanheise.just_audio;

import android.content.Context;
import android.net.Uri;
import android.os.Process;

import androidx.media3.common.C;
import androidx.media3.common.MediaItem;
import androidx.media3.common.MimeTypes;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.common.util.UriUtil;
import androidx.media3.database.StandaloneDatabaseProvider;
import androidx.media3.datasource.DataSource;
import androidx.media3.datasource.DataSpec;
import androidx.media3.datasource.DefaultHttpDataSource;
import androidx.media3.datasource.cache.CacheDataSource;
import androidx.media3.datasource.cache.CacheWriter;
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor;
import androidx.media3.datasource.cache.SimpleCache;
import androidx.media3.exoplayer.hls.HlsDataSourceFactory;
import androidx.media3.exoplayer.hls.HlsMediaSource;
import androidx.media3.exoplayer.hls.playlist.HlsMediaPlaylist;
import androidx.media3.exoplayer.hls.playlist.HlsPlaylist;
import androidx.media3.exoplayer.hls.playlist.HlsPlaylistParser;
import androidx.media3.exoplayer.upstream.ParsingLoadable;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/** Only signed Noise 7 audio segments use disk storage. Playlists stay live. */
@androidx.annotation.OptIn(markerClass = UnstableApi.class)
final class NoiseAudioCache implements MethodChannel.MethodCallHandler {
    private static final Pattern SEGMENT = Pattern.compile(
            "/v1/[0-9]+/[a-f0-9]+/hls/([0-9]+)/(64k|128k|256k)/(segment_[0-9]+\\.ts)");
    private static final Pattern SCOPE = Pattern.compile("noise7-[0-9a-f]{64}");
    private static final long LIMIT = 500_000_000L;
    private static final long INTRO_US = 30_000_000L;
    private static SimpleCache shared;
    private static volatile String lastVariant = "128k";

    // Media3 requires exactly one owner per cache directory for the process.
    private static synchronized SimpleCache cache(Context context) {
        if (shared == null) {
            Context app = context.getApplicationContext();
            shared = new SimpleCache(new File(app.getCacheDir(), "noise7-media3"),
                    new LeastRecentlyUsedCacheEvictor(LIMIT), new StandaloneDatabaseProvider(app));
        }
        return shared;
    }

    private static CacheDataSource.Factory segments(Context context, DataSource.Factory upstream,
                                                     String scope, boolean playback) {
        return new CacheDataSource.Factory()
                .setCache(cache(context))
                .setUpstreamDataSourceFactory(upstream)
                .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR)
                .setCacheKeyFactory(spec -> {
                    Matcher match = SEGMENT.matcher(String.valueOf(spec.uri.getPath()));
                    if (!match.matches()) {
                        // Never alias different resources that happen to share a filename.
                        return scope + "/" + java.util.UUID.nameUUIDFromBytes(
                                spec.uri.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
                    }
                    if (playback) lastVariant = match.group(2);
                    // Signed path credentials change on every play. Track IDs identify
                    // immutable uploads and each bitrate has its own segment sequence.
                    return scope + "/" + match.group(1) + "/" + match.group(2) + "/" + match.group(3);
                });
    }

    static HlsMediaSource source(Context context, Uri uri, DataSource.Factory upstream) {
        String scope = uri.getFragment();
        boolean managed = scope != null && SCOPE.matcher(scope).matches();
        Uri remote = managed ? uri.buildUpon().fragment(null).build() : uri;
        HlsDataSourceFactory factory = type -> {
            if (managed && type == C.DATA_TYPE_MEDIA) {
                try {
                    return segments(context, upstream, scope, true).createDataSource();
                } catch (RuntimeException ignored) {
                    // An unavailable cache must not prevent network playback.
                }
            }
            return upstream.createDataSource();
        };
        return new HlsMediaSource.Factory(factory).createMediaSource(
                new MediaItem.Builder().setUri(remote).setMimeType(MimeTypes.APPLICATION_M3U8).build());
    }

    private final Context context;
    private final ExecutorService workers = Executors.newFixedThreadPool(2, runnable ->
            new Thread(() -> {
                Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND);
                runnable.run();
            }, "noise7-prefetch"));
    private final List<Future<?>> tasks = new ArrayList<>();
    private final List<CacheWriter> writers = new ArrayList<>();
    private int generation;

    NoiseAudioCache(Context context) {
        this.context = context;
    }

    @Override
    public synchronized void onMethodCall(MethodCall call, MethodChannel.Result result) {
        if ("cancel".equals(call.method)) {
            cancel();
        } else if ("prefetch".equals(call.method)) {
            cancel();
            int ticket = generation;
            String url = call.argument("url");
            String scope = call.argument("scope");
            if (url != null && scope != null && SCOPE.matcher(scope).matches()) {
                tasks.add(workers.submit(() -> prepare(ticket, Uri.parse(url), scope)));
            }
        } else {
            result.notImplemented();
            return;
        }
        result.success(null);
    }

    private void prepare(int ticket, Uri master, String scope) {
        try {
            // The server emits the same three relative variant paths for every track.
            Uri index = UriUtil.resolveToUri(master.toString(), lastVariant + "/index.m3u8");
            DefaultHttpDataSource.Factory http = new DefaultHttpDataSource.Factory()
                    .setConnectTimeoutMs(5000).setReadTimeoutMs(8000);
            HlsPlaylist playlist = ParsingLoadable.load(http.createDataSource(),
                    new HlsPlaylistParser(), index, C.DATA_TYPE_MANIFEST);
            if (!(playlist instanceof HlsMediaPlaylist)) return;
            CacheDataSource.Factory factory = segments(context, http, scope, false);
            for (HlsMediaPlaylist.Segment segment : ((HlsMediaPlaylist) playlist).segments) {
                if (segment.relativeStartTimeUs >= INTRO_US) break;
                if (!segment.url.matches("segment_[0-9]+\\.ts")) continue;
                Uri uri = UriUtil.resolveToUri(index.toString(), segment.url);
                synchronized (this) {
                    if (ticket != generation) return;
                    tasks.add(workers.submit(() -> download(ticket, factory, uri)));
                }
            }
        } catch (IOException | RuntimeException ignored) {
            // A normal play obtains fresh authorization and retries on demand.
        }
    }

    private void download(int ticket, CacheDataSource.Factory factory, Uri uri) {
        CacheWriter writer = new CacheWriter(factory.createDataSourceForDownloading(),
                new DataSpec(uri), null, null);
        synchronized (this) {
            if (ticket != generation) return;
            writers.add(writer);
        }
        try {
            writer.cache();
        } catch (IOException ignored) {
            // Cancellation or a transient network failure.
        } finally {
            synchronized (this) {
                writers.remove(writer);
            }
        }
    }

    synchronized void cancel() {
        generation++;
        for (CacheWriter writer : writers) writer.cancel();
        for (Future<?> task : tasks) task.cancel(true);
        tasks.clear();
        writers.clear();
    }

    void close() {
        cancel();
        workers.shutdownNow();
    }
}
