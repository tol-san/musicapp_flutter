import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/network/dio_client.dart';
import '../../core/storage/audio_cache_stub.dart'
    if (dart.library.io) '../../core/storage/audio_cache.dart';
import '../../core/storage/session_cache.dart';
import '../auth/state/auth_controller.dart';

bool get usesIOSPlayer =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

AudioPlayer createMusicPlayer() => AudioPlayer(
  audioLoadConfiguration: const AudioLoadConfiguration(
    darwinLoadControl: DarwinLoadControl(
      preferredForwardBufferDuration: Duration(seconds: 60),
      automaticallyWaitsToMinimizeStalling: true,
      canUseNetworkResourcesForLiveStreamingWhilePaused: false,
    ),
    androidLoadControl: AndroidLoadControl(
      minBufferDuration: Duration(seconds: 30),
      maxBufferDuration: Duration(seconds: 60),
      bufferForPlaybackDuration: Duration(seconds: 1),
      bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
      backBufferDuration: Duration(seconds: 30),
      prioritizeTimeOverSizeThresholds: true,
    ),
  ),
);

final musicProvider = Provider.autoDispose((ref) {
  // Signed storage requests must never pass through the session interceptor.
  final storage = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  ref.onDispose(() => storage.close(force: true));
  final userId = ref.watch(
    authControllerProvider.select((auth) => auth.value?.id),
  );
  final audio = userId == null ? null : AudioCache(storage, userId);
  if (audio != null) ref.onDispose(audio.dispose);
  return MusicApi(
    ref.watch(dioProvider),
    storage,
    cache: ref.read(authControllerProvider.notifier).cache,
    audio: audio,
  );
});

const formats = {
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'flac': 'audio/flac',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
};

typedef Json = Map<String, dynamic>;

class Track {
  final int id;
  final String title, status, visibility;
  final int? seconds;
  final String artist;
  final String? cover;
  final bool liked;
  Track(Json data)
    : id = data['id'],
      title = data['title'],
      status = data['status'],
      visibility = data['visibility'],
      seconds = data['duration_sec'],
      artist = data['artists'] ?? '',
      cover = data['cover_url'],
      liked = data['is_liked'] ?? false;
  bool get pending => status != 'ready' && status != 'failed';
}

class MusicApi {
  MusicApi(this.api, this.storage, {SessionCache? cache, AudioCache? audio})
    : _cache = cache,
      _audio = audio;
  final SessionCache? _cache;
  final AudioCache? _audio;
  final Dio api, storage;

  Future<String?> artist() async {
    try {
      return (await api.get<Json>('/me/artist')).data!['name'] as String;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> createArtist(String name, String username) =>
      api.post('/artists', data: {'name': name, 'username': username});

  Future<String?> lyrics(int id) async {
    try {
      final key = 'lyrics/$id';
      final cached = await _cache?.read<String>(
        key,
        (value) => value as String,
      );
      if (cached != null) return cached;
      final response = await api.get<Json>('/tracks/$id/lyrics');
      final text = response.data?['lyrics'];
      if (text is! String || text.trim().isEmpty) return null;
      await _cache?.write(key, text.trim(), const Duration(days: 7));
      return text.trim();
    } on DioException {
      return null;
    }
  }

  Future<List<Track>> tracks() async {
    final result = await api.get<List>('/me/tracks');
    return result.data!.cast<Json>().map(Track.new).toList();
  }

  Future<Json> ticket(String mime, int size) async => (await api.post<Json>(
    '/uploads',
    data: {'content_type': mime, 'size': size},
  )).data!;

  Future<void> put(
    Json ticket,
    PlatformFile file,
    int size,
    ProgressCallback progress,
  ) async {
    await storage.put(
      ticket['upload_url'],
      data: file.readAsByteStream(),
      options: Options(
        headers: {
          ...ticket['headers'] as Map<String, dynamic>,
          'Content-Length': size,
        },
        followRedirects: false,
        sendTimeout: const Duration(minutes: 15),
        responseType: ResponseType.plain,
      ),
      onSendProgress: progress,
    );
  }

  Future<void> register(String id, String title) => api.post(
    '/tracks',
    data: {'upload_id': id, 'title': title, 'rights_confirmed': true},
  );

  Future<Map<String, List<int>>> homeSongs() async {
    Map<String, List<int>> decode(dynamic data) => {
      for (final section in (data['sections'] as List).cast<Json>())
        if (section['type'] == 'tracks')
          section['key'] as String: (section['items'] as List)
              .cast<Json>()
              .map((e) => e['id'] as int)
              .toList(),
    };

    final cached = await _cache?.read('home', decode);
    if (cached != null) return cached;
    final result = await api.get<Json>('/home', queryParameters: {'limit': 5});
    final home = decode(result.data!);
    await _cache?.write('home', result.data!, const Duration(minutes: 5));
    return home;
  }

  Future<List<Track>> published() async {
    List<Track> decode(dynamic data) =>
        (data as List).cast<Json>().map(Track.new).toList();

    final cached = await _cache?.read('tracks', decode);
    if (cached != null) return cached;
    final rows = await api.get<List>(
      '/tracks',
      queryParameters: {'limit': 100},
    );
    final tracks = decode(rows.data!);
    // Leave Retry functional when the catalog is initially empty.
    if (tracks.isNotEmpty) {
      await _cache?.write('tracks', rows.data!, const Duration(minutes: 15));
    }
    return tracks;
  }

  Future<void> like(int id, bool liked) async {
    final path = '/tracks/$id/like';
    if (liked) {
      await api.post(path);
    } else {
      await api.delete(path);
    }
    await _cache?.remove('tracks');
  }

  Future<void> reportPlay(int id, int seconds) async {
    await api.post(
      '/plays',
      data: {'track_id': id, 'seconds_listened': seconds},
    );
  }

  String? directUrl(String url) => _audio?.directUrl(url);

  Future<Json> _authorize(int id) async =>
      (await api.get<Json>('/tracks/$id/stream')).data!;

  Future<String> freshDirectStream(int id) async =>
      (await _authorize(id))['url'] as String;

  Future<String> stream(int id) async => (await streamDetails(id)).url;

  Future<({String url, DateTime? expires})> streamDetails(int id) async {
    // Always ask for playback permission, even if every segment is on disk.
    final data = await _authorize(id);
    final url = data['url'] as String;
    final expires = DateTime.tryParse(data['expires_at'] as String? ?? '');
    final source = _audio == null || expires == null
        ? url
        : await _audio.stream(id, url, expires);
    return (url: source, expires: expires);
  }
}

// A null position suspends speculative downloads.
typedef Prefetch = void Function(int? position, int? nextId);

/// Retry the original signed URL if the cache integration is unavailable.
/// A superseded selection must never take over the player during the retry.
extension PlaybackSource on MusicApi {
  Future<Prefetch?> loadStream(
    int id,
    Future<Duration?> Function(String) setUrl,
    bool Function() isCurrent, {
    String? preparedUrl,
  }) async {
    final url = preparedUrl ?? await stream(id);
    if (!isCurrent()) return null;
    try {
      final loading = setUrl(url);
      if (usesIOSPlayer && url.startsWith('http://127.0.0.1:')) {
        await loading.timeout(const Duration(seconds: 15));
      } else {
        await loading;
      }
    } catch (_) {
      if (!isCurrent()) return null;
      final direct = directUrl(url);
      if (direct == null) rethrow;
      await setUrl(direct);
      return null;
    }
    if (!isCurrent()) return null;
    if (!url.startsWith('http://127.0.0.1:') &&
        !Uri.parse(url).fragment.startsWith('noise7-'))
      return null;
    final cache = _audio;
    if (cache == null) return null;
    return (position, nextId) => cache.prefetch(url, position, nextId, api);
  }
}
