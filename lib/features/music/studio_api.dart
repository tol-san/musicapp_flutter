part of 'music_api.dart';

typedef CoverPreview = ({String url, Uint8List bytes});

class CoverPreviews extends ValueNotifier<Map<int, CoverPreview>> {
  CoverPreviews() : super({});

  // Keep pending images separate so a failed upload reveals the saved cover.
  final pending = ValueNotifier<Map<int, Uint8List>>({});

  void save(int id, String url, Uint8List bytes) {
    final next = Map.of(value)..remove(id);
    next[id] = (url: url, bytes: bytes);
    if (next.length > 4) next.remove(next.keys.first);
    value = next;
  }

  // Ignore reads that started before the latest upload.
  void reconcile(
    Map<int, CoverPreview> before,
    Map<int, String?> urls, {
    bool complete = false,
  }) {
    if (before.isEmpty || !identical(before, value)) return;
    final next = Map.of(before)
      ..removeWhere(
        (id, preview) =>
            (complete || urls.containsKey(id)) && urls[id] != preview.url,
      );
    if (next.length != before.length) value = next;
  }
}

class StudioProfile {
  StudioProfile(Json j)
    : name = j['name'],
      username = j['username'],
      bio = j['bio'] ?? '',
      image = j['image_url'];
  final String name, username, bio;
  final String? image;
}

class Release {
  Release(Json j)
    : id = j['id'],
      title = j['title'],
      cover = j['cover_url'],
      date = j['release_date'],
      published = j['published_at'] != null,
      scheduledAt = DateTime.tryParse(j['scheduled_at'] ?? '')?.toLocal(),
      artist = j['artist']?['name'],
      tracks = (j['tracks'] as List? ?? [])
          .cast<Json>()
          .map(Track.new)
          .toList();
  final int id;
  final String title;
  final String? cover, date, artist;
  final bool published;
  final DateTime? scheduledAt;
  final List<Track> tracks;
}

class SongStats {
  SongStats(Json j)
    : id = j['id'],
      title = j['title'],
      plays = j['plays'],
      listeners = j['unique_listeners'],
      likes = j['likes'];
  final int id, plays, listeners, likes;
  final String title;
}

class Dashboard {
  Dashboard(Json j)
    : plays = j['plays'],
      listeners = j['unique_listeners'],
      likes = j['likes'],
      followers = j['followers'],
      top = (j['top_tracks'] as List).cast<Json>().map(SongStats.new).toList(),
      songs = (j['tracks'] as List).cast<Json>().map(SongStats.new).toList();
  final int plays, listeners, likes, followers;
  final List<SongStats> top, songs;
}

enum Metric {
  plays('Plays', 'plays'),
  listeners('Listeners', 'unique_listeners'),
  follows('Net follows', 'follower_change'),
  likes('Net likes', 'like_change');

  const Metric(this.label, this.field);
  final String label, field;
  bool get engagement => this == follows || this == likes;
}

class Audience {
  Audience(Json j)
    : current = j['current'],
      previous = j['previous'],
      change = j['change'],
      daily = (j['daily'] as List).cast<Json>(),
      countries = (j['countries'] as List).cast<Json>(),
      since = DateTime.parse(j['engagement_tracked_since']).toLocal(),
      start = DateTime.parse(j['starts_at']).toLocal(),
      end = DateTime.parse(j['ends_at']).toLocal();
  final Json current, previous, change;
  final List<Json> daily, countries;
  final DateTime since, start, end;
}

extension StudioApi on MusicApi {
  Future<StudioProfile> profile() async => StudioProfile(await _artistData());
  Future<Dashboard> dashboard(int days) async => Dashboard(
    (await api.get<Json>(
      '/me/analytics',
      queryParameters: {'days': days},
    )).data!,
  );
  Future<Audience> audience(int days) async => Audience(
    (await api.get<Json>(
      '/me/analytics/audience',
      queryParameters: {'days': days},
    )).data!,
  );
  Future<Track> track(int id) async {
    final before = trackPreviews.value;
    final track = Track((await api.get<Json>('/tracks/$id')).data!);
    trackPreviews.reconcile(before, {id: track.cover});
    return track;
  }

  Future<List<Release>> releases() async {
    final before = albumPreviews.value;
    final list = (await api.get<List>('/me/albums')).data!
        .cast<Json>()
        .map(Release.new)
        .toList();
    albumPreviews.reconcile(before, {
      for (final a in list) a.id: a.cover,
    }, complete: true);
    return list;
  }

  Future<Release> release(int id) async {
    final before = albumPreviews.value;
    final tracksBefore = trackPreviews.value;
    final album = Release((await api.get<Json>('/me/albums/$id')).data!);
    albumPreviews.reconcile(before, {id: album.cover});
    trackPreviews.reconcile(tracksBefore, {
      for (final t in album.tracks) t.id: t.cover,
    });
    return album;
  }

  Future<void> _changed(Future<Response> request) async {
    await request;
    await _invalidateCatalog();
  }

  Future<void> _invalidateCatalog() async {
    catalogChanged = true;
    await Future.wait([
      if (_cache != null) ...[_cache.remove('home'), _cache.remove('tracks')],
    ]);
  }

  Future<void> updateProfile(String name, String username, String bio) =>
      _changed(
        api.patch(
          '/me/artist',
          data: {'name': name, 'username': username, 'bio': bio},
        ),
      );
  Future<void> updateTrack(int id, Json fields) =>
      _changed(api.patch('/tracks/$id', data: fields));
  Future<void> publish(int id, bool visible) =>
      _changed(api.post('/tracks/$id/${visible ? 'publish' : 'unpublish'}'));
  Future<void> removeTrack(Track t) => _changed(
    api.delete(
      '/tracks/${t.id}',
      queryParameters: {if (t.status == 'failed') 'only_failed': true},
    ),
  );
  Future<void> saveAlbum(int? id, String title, String? date) {
    final data = {'title': title, 'release_date': date};
    return _changed(
      id == null
          ? api.post('/albums', data: data)
          : api.patch('/albums/$id', data: data),
    );
  }

  Future<void> publishAlbum(int id, List<int> privateIds) => _changed(
    api.post('/albums/$id/publish', data: {'track_ids': privateIds}),
  );

  Future<void> removeAlbum(int id) => _changed(api.delete('/albums/$id'));
  Future<void> reorder(int id, List<int> ids) =>
      _changed(api.put('/albums/$id/order', data: {'track_ids': ids}));
  Future<void> schedule(int id, DateTime? at, {required bool album}) {
    final path = '/${album ? 'albums' : 'tracks'}/$id/schedule';
    return _changed(
      at == null
          ? api.delete(path)
          : api.put(path, data: {'scheduled_at': at.toUtc().toIso8601String()}),
    );
  }

  Future<void> artwork(Uint8List data, {int? album, int? track}) async {
    final options = Options(contentType: 'application/octet-stream');
    if (album == null && track == null) {
      if (pendingArtistPhoto.value != null) {
        throw const FormatException('An artist photo is already uploading.');
      }
      pendingArtistPhoto.value = data;
      try {
        final response = await api.put<Json>(
          '/me/artist/image',
          data: data,
          options: options,
        );
        final url = response.data?['image_url'] as String?;
        if (url == null || url.isEmpty) {
          throw const FormatException('The server did not return a photo URL.');
        }
        _photoRevision++;
        await _setPhoto(url, data);
      } finally {
        pendingArtistPhoto.value = null;
      }
      return;
    }
    final id = album ?? track!;
    final kind = album != null ? 'album' : 'track';
    final previews = album != null ? albumPreviews : trackPreviews;
    final pending = previews.pending;
    if (pending.value.containsKey(id)) {
      throw const FormatException('This cover is already uploading.');
    }
    pending.value = {...pending.value, id: data};
    try {
      final response = await api.put<Json>(
        '/${kind}s/$id/cover',
        data: data,
        options: options,
      );
      final url = response.data?['cover_url'];
      if (url is! String || url.trim().isEmpty) {
        throw FormatException('The server did not return a $kind cover URL.');
      }
      if (_cache != null) {
        try {
          await coverCache.putFile(url, data);
        } catch (_) {
          // A cache write failure must not undo a successful upload.
        }
      }
      previews.save(id, url, data);
      await _invalidateCatalog();
    } finally {
      pending.value = Map.of(pending.value)..remove(id);
    }
  }
}
