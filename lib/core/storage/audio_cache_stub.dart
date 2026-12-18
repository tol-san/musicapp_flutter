import 'package:dio/dio.dart';

// Browsers handle media caching through their own networking stack.
class AudioCache {
  AudioCache(Dio storage, int userId);
  Future<String> stream(int id, String url, DateTime expires) async => url;
  String? directUrl(String url) => null;
  void prefetch(String url, int? position, int? nextId, Dio api) {}
  void dispose() {}
}
