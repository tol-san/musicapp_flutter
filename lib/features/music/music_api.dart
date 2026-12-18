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
  Track(Json data)
    : id = data['id'],
      title = data['title'],
      status = data['status'],
      visibility = data['visibility'],
      seconds = data['duration_sec'];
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

  Future<String> stream(int id) async =>
      (await api.get<Json>('/tracks/$id/stream')).data!['url'] as String;
}
