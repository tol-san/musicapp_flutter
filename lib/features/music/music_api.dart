import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show ValueNotifier, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/network/dio_client.dart';
import '../../core/storage/audio_cache_stub.dart'
    if (dart.library.io) '../../core/storage/audio_cache.dart';
import '../../core/storage/session_cache.dart';
import '../../core/storage/cover_cache.dart';
import '../auth/state/auth_controller.dart';

import 'song_lyrics.dart';
export 'song_lyrics.dart';

part 'studio_api.dart';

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
  final music = MusicApi(
    ref.watch(dioProvider),
    storage,
    cache: ref.read(authControllerProvider.notifier).cache,
    audio: audio,
  );
  if (userId != null) unawaited(music.restorePlays());
  ref.onDispose(music.close);
  return music;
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

typedef ArtistCredit = ({int id, String name, String role, String? imageUrl});

class ArtistProfile {
  const ArtistProfile({
    this.imageUrl,
    this.bio = '',
    this.username,
    this.monthlyListeners,
    this.trackCount,
    this.albumCount,
    this.firstReleaseYear,
  });
  final String? imageUrl, username;
  final String bio;
  final int? monthlyListeners, trackCount, albumCount, firstReleaseYear;
}

class Track {
  final int id;
  final String title, status, visibility;
  final int? seconds;
  final String artist;
  final List<ArtistCredit> credits;
  final String description;
  final int? albumId, number;
  final Release? album;
  final String? releaseDate;
  final DateTime? scheduledAt;
  final String? cover;
  final bool liked;
  final int? plays;
  Track(Json data)
    : id = data['id'],
      title = data['title'],
      status = data['status'],
      visibility = data['visibility'],
      seconds = data['duration_sec'],
      artist = data['artists'] ?? '',
      credits = [
        for (final row
            in (data['artist_details'] as List? ?? []).whereType<Json>())
          if (row['id'] is int && row['name'] is String)
            (
              id: row['id'] as int,
              name: row['name'] as String,
              imageUrl: (row['image_url'] as String?)?.trim(),
              role: row['role'] == 'featured'
                  ? 'Featured Artist'
                  : 'Main Artist',
            ),
      ],
      description = data['description'] ?? '',
      albumId = data['album_id'],
      album = data['album'] is Json ? Release(data['album']) : null,
      number = data['track_number'],
      releaseDate = data['release_date'],
      scheduledAt = DateTime.tryParse(data['scheduled_at'] ?? '')?.toLocal(),
      cover = data['cover_url'],
      plays = data['plays'] as int?,
      liked = data['is_liked'] ?? false;
  bool get pending => status != 'ready' && status != 'failed';
}

class MusicApi {
  MusicApi(this.api, this.storage, {this._cache, this._audio});
  final SessionCache? _cache;
  final AudioCache? _audio;
  final Dio api, storage;
  final artistPhoto = ValueNotifier<({String url, Uint8List? bytes})?>(null);
  final pendingArtistPhoto = ValueNotifier<Uint8List?>(null);
  final albumPreviews = CoverPreviews();
  final trackPreviews = CoverPreviews();
  int _photoRevision = 0;

  static const _photoKey = 'artist-photo';
  late final Future<void> _restorePhoto = _loadPhoto();

  Future<void> _loadPhoto() async {
    final saved = await _cache?.read<String>(_photoKey, (v) => v as String);
    if (saved != null && artistPhoto.value == null) {
      artistPhoto.value = (url: saved, bytes: null);
    }
  }

  Future<void> _setPhoto(String? url, [Uint8List? bytes]) async {
    if (url == null || url.isEmpty) {
      artistPhoto.value = null;
      await _cache?.remove(_photoKey);
      return;
    }
    artistPhoto.value = (url: url, bytes: bytes);
    await _cache?.write(_photoKey, url, const Duration(days: 30));
    if (bytes != null && _cache != null) {
      try {
        await coverCache.putFile(url, bytes);
      } catch (_) {
        // The upload succeeded even if local storage is unavailable.
      }
    }
  }

  Future<Json> _artistData() async {
    final revision = ++_photoRevision;
    if (artistPhoto.value == null && _cache != null) {
      await _restorePhoto;
    }
    late final Json data;
    try {
      data = (await api.get<Json>('/me/artist')).data!;
    } on DioException catch (e) {
      if (revision == _photoRevision && e.response?.statusCode == 404) {
        await _setPhoto(null);
      }
      rethrow;
    }
    final url = data['image_url'] as String?;
    // A read started before a successful upload must not replace its preview.
    if (revision == _photoRevision && url != artistPhoto.value?.url) {
      await _setPhoto(url);
    }
    return data;
  }

  bool catalogChanged = false;
  void Function()? pauseListener;
  String? _country;
  bool _countryLoaded = false;

  Future<String?> listeningCountry() async {
    if (!_countryLoaded) {
      final saved = await _cache?.read<String>(
        'listening-country',
        (v) => v as String,
      );
      if (!_countryLoaded) _country = saved;
      _countryLoaded = true;
    }
    return _country;
  }

  Future<void> setListeningCountry(String? code) async {
    final value = code?.trim().toUpperCase();
    if (value != null && !RegExp(r'^[A-Z]{2}$').hasMatch(value)) {
      throw const FormatException('Enter a two-letter country code.');
    }
    _countryLoaded = true;
    _country = value;
    if (value == null) {
      await _cache?.remove('listening-country');
    } else {
      await _cache?.write(
        'listening-country',
        value,
        const Duration(days: 365),
      );
    }
  }

  Future<String?> artist() async {
    try {
      return (await _artistData())['name'] as String;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> createArtist(String name, String username) =>
      api.post('/artists', data: {'name': name, 'username': username});

  Future<List<Track>> artistTopTracks(int id) async {
    final songs = <Track>[];
    while (true) {
      final rows = (await api.get<List>(
        '/artists/$id/top-tracks',
        queryParameters: {'limit': 100, 'offset': songs.length},
      )).data!;
      songs.addAll(rows.map((row) => Track(row as Json)));
      if (rows.length < 100) return songs;
    }
  }

  Future<ArtistProfile?> artistProfile(int id) async {
    try {
      final data = (await api.get<Json>('/artists/$id')).data;
      if (data == null || data['id'] != id) return null;
      return ArtistProfile(
        username: (data['username'] as String?)?.trim(),
        monthlyListeners: data['monthly_listeners'] as int?,
        trackCount: data['track_count'] as int?,
        albumCount: data['album_count'] as int?,
        firstReleaseYear: data['first_release_year'] as int?,
        imageUrl: (data['image_url'] as String?)?.trim(),
        bio: (data['bio'] as String?)?.trim() ?? '',
      );
    } on DioException {
      return null;
    }
  }

  Future<SongLyrics?> lyrics(int id) async {
    final key = 'timed-lyrics/$id';
    try {
      final response = await api.get<Json>('/tracks/$id/lyrics');
      final data = response.data;
      if (data == null || data['lyrics'] is! String) return null;
      final lyrics = SongLyrics.fromJson(data);
      if (lyrics.text.isEmpty) return null;
      await _cache?.write(key, data, const Duration(days: 7));
      return lyrics;
    } on DioException catch (e) {
      if (e.response != null) {
        if (e.response?.statusCode == 404) await _cache?.remove(key);
        return null;
      }
      return _cache?.read<SongLyrics>(
        key,
        (v) => SongLyrics.fromJson(v as Json),
      );
    }
  }

  Future<void> saveLyrics(
    int id,
    String source, {
    required String format,
  }) async {
    await api.put(
      '/me/tracks/$id/lyrics',
      data: {'lyrics': source, 'format': format},
    );
    await _cache?.remove('timed-lyrics/$id');
  }

  Future<List<Track>> tracks() async {
    final before = trackPreviews.value;
    final result = await api.get<List>('/me/tracks');
    final tracks = result.data!.cast<Json>().map(Track.new).toList();
    trackPreviews.reconcile(before, {for (final t in tracks) t.id: t.cover});
    return tracks;
  }

  Future<Json> ticket(String mime, int size) async => (await api.post<Json>(
    '/uploads',
    data: {'content_type': mime, 'size': size},
  )).data!;

  Future<void> cancelUpload(String id) async {
    try {
      await api.delete('/uploads/$id');
    } on DioException catch (e) {
      // A lost registration response may mean the ticket already became a track.
      if (e.response?.statusCode != 404) rethrow;
    }
  }

  Future<void> retryTrack(int id) async {
    await api.post('/tracks/$id/retry');
  }

  Future<void> deleteFailedTrack(int id) async {
    await api.delete('/tracks/$id', queryParameters: {'only_failed': true});
  }

  Future<void> put(
    Json ticket,
    PlatformFile file,
    int size,
    ProgressCallback progress, {
    CancelToken? cancelToken,
  }) async {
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
      cancelToken: cancelToken,
    );
  }

  Future<void> register(String id, String title, {String description = ''}) =>
      api.post(
        '/tracks',
        data: {
          'upload_id': id,
          'title': title,
          if (description.isNotEmpty) 'description': description,
          'rights_confirmed': true,
        },
      );

  Future<Map<String, List<Track>>> homeSongs({bool fresh = false}) async {
    Map<String, List<Track>> decode(dynamic data) => {
      for (final section in (data['sections'] as List).cast<Json>())
        if (section['type'] == 'tracks')
          section['key'] as String: (section['items'] as List)
              .cast<Json>()
              .map(Track.new)
              .toList(),
    };
    if (!fresh) {
      final cached = await _cache?.read('home', decode);
      if (cached != null) return cached;
    }
    final revision = _homeRevision;
    final result = await api.get<Json>('/home', queryParameters: {'limit': 5});
    final home = decode(result.data!);
    if (revision == _homeRevision) {
      await _cache?.write('home', result.data!, const Duration(minutes: 5));
    }
    return home;
  }

  Future<Json> search(String query, int offset, CancelToken cancel) async {
    final response = await api.get<Json>(
      '/search',
      queryParameters: {'q': query.trim(), 'offset': offset, 'limit': 20},
      cancelToken: cancel,
    );
    return response.data!;
  }

  Future<Track> trackById(int id) async =>
      Track((await api.get<Json>('/tracks/$id')).data!);

  Future<List<Release>> albumPage(int offset) async {
    final rows = await api.get<List>(
      '/albums',
      queryParameters: {'limit': 20, 'offset': offset},
    );
    return rows.data!.cast<Json>().map(Release.new).toList();
  }

  Future<List<Release>> publishedAlbums() async {
    final rows = await api.get<List>('/albums', queryParameters: {'limit': 20});
    return rows.data!.cast<Json>().map(Release.new).toList();
  }

  Future<List<Track>> albumSongs(int id) async {
    final response = await api.get<Json>('/albums/$id');
    return Release(response.data!).tracks;
  }

  Future<List<Track>> published() => catalogPage(0);

  Future<List<Track>> catalogPage(int offset, {bool fresh = false}) async {
    List<Track> decode(dynamic data) =>
        (data as List).cast<Json>().map(Track.new).toList();

    final revision = _catalogRevision;
    final cached = fresh || offset != 0
        ? null
        : await _cache?.read('tracks', decode);
    if (cached != null) return cached;
    final rows = await api.get<List>(
      '/tracks',
      queryParameters: {'limit': 100, if (offset != 0) 'offset': offset},
    );
    final tracks = decode(rows.data!);
    // Leave Retry functional when the catalog is initially empty.
    if (revision != _catalogRevision) return tracks;
    if (offset == 0 && tracks.isNotEmpty) {
      await _cache?.write('tracks', rows.data!, const Duration(minutes: 15));
    }
    if (offset == 0 && tracks.isEmpty) await _cache?.remove('tracks');
    return tracks;
  }

  Future<List<({int id, String name, bool public})>> personalPlaylists() async {
    final rows = (await api.get<List>('/me/playlists')).data!;
    return [
      for (final row in rows)
        (
          id: row['id'] as int,
          name: row['name'] as String,
          public: row['is_public'] as bool,
        ),
    ];
  }

  Future<int> createPlaylist(String name) async {
    final response = await api.post<Json>('/playlists', data: {'name': name});
    return response.data!['id'] as int;
  }

  Future<void> addPlaylistTrack(int playlistId, int trackId) async {
    await api.post(
      '/playlists/$playlistId/tracks',
      data: {'track_id': trackId},
    );
  }

  Future<List<Track>> similarTracks(int id) async {
    final rows = (await api.get<List>('/tracks/$id/similar')).data!;
    return rows.cast<Json>().map(Track.new).toList();
  }

  Future<List<Track>> playlistSongs(int id) async {
    final data = (await api.get<Json>('/playlists/$id')).data!;
    return [for (final row in data['tracks']) Track(row)];
  }

  Future<List<Track>> recentSongs() async {
    final rows = (await api.get<List>('/me/recently-played')).data!;
    return [for (final row in rows) Track(row)];
  }

  Future<List<ArtistCredit>> followedArtists() async {
    final artists = <ArtistCredit>[];
    while (true) {
      final rows = (await api.get<List>(
        '/me/following',
        queryParameters: {'limit': 100, 'offset': artists.length},
      )).data!;
      for (final a in rows) {
        artists.add((
          id: a['id'] as int,
          name: a['name'] as String,
          imageUrl: a['image_url'] as String?,
          role: 'Artist',
        ));
      }
      if (rows.length < 100) return artists;
    }
  }

  Future<bool> isFollowing(int artistId) async {
    var offset = 0;
    while (true) {
      final rows = (await api.get<List>(
        '/me/following',
        queryParameters: {'limit': 100, 'offset': offset},
      )).data!;
      if (rows.any((artist) => artist['id'] == artistId)) return true;
      if (rows.length < 100) return false;
      offset += rows.length;
    }
  }

  Future<void> setFollowing(int artistId, bool following) async {
    final route = '/artists/$artistId/follow';
    if (following) {
      await api.post(route);
    } else {
      await api.delete(route);
    }
    await invalidateHome();
  }

  Future<void> like(int id, bool liked) async {
    final path = '/tracks/$id/like';
    if (liked) {
      await api.post(path);
    } else {
      await api.delete(path);
    }
    await invalidateCatalog();
  }

  int _catalogRevision = 0;
  Future<void> invalidateCatalog() async {
    _catalogRevision++;
    await Future.wait([
      if (_cache != null) _cache.remove('tracks'),
      invalidateHome(),
    ]);
  }

  int _homeRevision = 0;
  Future<void> invalidateHome() async {
    _homeRevision++;
    await _cache?.remove('home');
  }

  Future<void> reportPlay(int id, int seconds) async {
    final country = await listeningCountry();
    if (_closed) return;
    final result = await api.post(
      '/plays',
      data: {
        'track_id': id,
        'seconds_listened': seconds,
        'country_code': ?country,
      },
    );
    if (result.data is! Json || result.data['counted'] != false) {
      await invalidateHome();
    }
  }

  final _pendingPlays = <int, ({int seconds, DateTime until})>{};
  static const _playKey = 'pending-plays';
  Future<void>? _restoring;
  Future<void> restorePlays() => _restoring ??= _restorePlays();
  Future<void> _restorePlays() async {
    final rows = await _cache?.read(
      _playKey,
      (data) => (data as List).cast<Json>(),
    );
    if (_closed || rows == null) return;
    try {
      for (final row in rows.take(32)) {
        final until = DateTime.fromMillisecondsSinceEpoch(row['until']);
        if (until.isAfter(DateTime.now())) {
          _pendingPlays[row['id'] as int] = (
            seconds: row['seconds'] as int,
            until: until,
          );
        }
      }
    } catch (_) {
      await _cache?.remove(_playKey);
    }
    if (_pendingPlays.isNotEmpty) await retryPlays();
  }

  Future<void> _savePlays() async {
    if (_cache == null || _closed) return;
    if (_pendingPlays.isEmpty) {
      await _cache.remove(_playKey);
      return;
    }
    await _cache.write(_playKey, [
      for (final entry in _pendingPlays.entries)
        {
          'id': entry.key,
          'seconds': entry.value.seconds,
          'until': entry.value.until.millisecondsSinceEpoch,
        },
    ], const Duration(minutes: 4));
  }

  Timer? _retry;
  bool _closed = false, _flushing = false;
  void close() {
    _closed = true;
    _retry?.cancel();
    _pendingPlays.clear();
  }

  // Finish retries inside the backend's five-minute deduplication window.
  Future<void> submitPlay(int id, int seconds) async {
    if (_closed) return;
    await _restoring;
    if (_closed) return;
    _pendingPlays.putIfAbsent(
      id,
      () => (
        seconds: seconds,
        until: DateTime.now().add(const Duration(minutes: 4)),
      ),
    );
    if (_pendingPlays.length > 32) {
      _pendingPlays.remove(_pendingPlays.keys.first);
    }
    await _savePlays();
    await retryPlays();
  }

  Future<void> retryPlays() async {
    if (_flushing || _closed) return;
    _flushing = true;
    _retry?.cancel();
    try {
      for (final id in _pendingPlays.keys.toList()) {
        final pending = _pendingPlays[id];
        if (_closed || pending == null) break;
        if (pending.until.isAfter(DateTime.now())) {
          try {
            await reportPlay(id, pending.seconds);
          } catch (error) {
            if (temporaryFailure(error)) break;
          }
        }
        _pendingPlays.remove(id);
      }
    } finally {
      await _savePlays();
      _flushing = false;
      if (!_closed && _pendingPlays.isNotEmpty) {
        _retry = Timer(const Duration(seconds: 20), retryPlays);
      }
    }
  }

  Future<Json?> playback() async {
    try {
      return (await api.get<Json>('/me/playback')).data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> savePlayback(Json data) async {
    if (!_closed) await api.put('/me/playback', data: data);
  }

  String? directUrl(String url) => _audio?.directUrl(url);

  Future<Json> _authorize(int id) async =>
      (await api.get<Json>('/tracks/$id/stream')).data!;

  Future<({String url, DateTime? expires})> directDetails(int id) async {
    final data = await _authorize(id);
    return (
      url: data['url'] as String,
      expires: DateTime.tryParse(data['expires_at'] ?? ''),
    );
  }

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
        !Uri.parse(url).fragment.startsWith('noise7-')) {
      return null;
    }
    final cache = _audio;
    if (cache == null) return null;
    return (position, nextId) => cache.prefetch(url, position, nextId, api);
  }
}
