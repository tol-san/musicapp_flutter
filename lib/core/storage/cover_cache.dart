import 'package:flutter_cache_manager/flutter_cache_manager.dart';

const _lifetime = Duration(days: 30);

final coverCache = CacheManager(
  Config('song_covers', stalePeriod: _lifetime, fileService: _CoverService()),
);

// stalePeriod governs cleanup of unused files. validTill controls revalidation.
class _CoverService extends HttpFileService {
  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async => _CoverResponse(await super.get(url, headers: headers));
}

class _CoverResponse implements FileServiceResponse {
  _CoverResponse(this.response);
  final FileServiceResponse response;
  @override
  final validTill = DateTime.now().add(_lifetime);
  @override
  Stream<List<int>> get content => response.content;
  @override
  int? get contentLength => response.contentLength;
  @override
  int get statusCode => response.statusCode;
  @override
  String? get eTag => response.eTag;
  @override
  String get fileExtension => response.fileExtension;
}
