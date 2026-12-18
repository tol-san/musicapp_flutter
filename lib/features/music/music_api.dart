import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/dio_client.dart';

final musicProvider = Provider.autoDispose((ref) {
  // Signed storage requests must never pass through the session interceptor.
  final storage = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  ref.onDispose(() => storage.close(force: true));
  return MusicApi(ref.watch(dioProvider), storage);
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
  MusicApi(this.api, this.storage);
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
      final response = await api.get<Json>('/tracks/$id/lyrics');
      final text = response.data?['lyrics'];
      return text is String && text.trim().isNotEmpty ? text.trim() : null;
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
    final result = await api.get<Json>('/home', queryParameters: {'limit': 5});
    return {
      for (final section in (result.data!['sections'] as List).cast<Json>())
        if (section['type'] == 'tracks')
          section['key'] as String: (section['items'] as List)
              .cast<Json>()
              .map((e) => e['id'] as int)
              .toList(),
    };
  }

  Future<List<Track>> published() async {
    final rows = await api.get<List>(
      '/tracks',
      queryParameters: {'limit': 100},
    );
    return rows.data!.cast<Json>().map(Track.new).toList();
  }

  Future<void> like(int id, bool liked) async {
    final path = '/tracks/$id/like';
    if (liked) {
      await api.post(path);
    } else {
      await api.delete(path);
    }
  }

  Future<void> reportPlay(int id, int seconds) async {
    await api.post(
      '/plays',
      data: {'track_id': id, 'seconds_listened': seconds},
    );
  }

  Future<String> stream(int id) async =>
      (await api.get<Json>('/tracks/$id/stream')).data!['url'] as String;
}
