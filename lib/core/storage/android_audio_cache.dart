part of 'audio_cache.dart';

/// Media3 buffers the current track. Only the next track needs a separate
/// request, and its signed URL is never sent to the current player.
class _AndroidAudioCache {
  _AndroidAudioCache(int userId)
    : scope = 'noise7-${sha256.convert(utf8.encode('${Env.apiUrl}/$userId'))}' {
    unawaited(_legacyCleanup);
  }

  // Remove only the old Android proxy's generated segments, once per process.
  // Otherwise an upgrade could retain another 500 MB outside Media3's budget.
  static final _legacyCleanup = _removeOldSegments();
  static Future<void> _removeOldSegments() async {
    try {
      final directory = Directory(
        '${(await getTemporaryDirectory()).path}/audio_v1',
      );
      if (!await directory.exists()) return;
      final generated = RegExp(r'^[a-f0-9]{64}\.ts(?:\.part)?$');
      await for (final entry in directory.list(followLinks: false)) {
        if (entry is File && generated.hasMatch(entry.uri.pathSegments.last)) {
          await entry.delete();
        }
      }
    } catch (_) {
      // Temporary storage may already have been reclaimed by Android.
    }
  }

  static const _channel = MethodChannel('noise7/audio_cache');
  final String scope;
  int? _target;
  CancelToken? _authorization;
  DateTime? _retryAfter;

  // The plugin removes the fragment before loading the remote playlist.
  String playbackUri(Uri origin) => origin.replace(fragment: scope).toString();

  void update(Dio api, int? nextId) {
    if (nextId == _target) {
      final retry = _retryAfter;
      if (retry == null || DateTime.now().isBefore(retry)) return;
    }
    cancel();
    if (nextId == null) return;
    final token = CancelToken();
    _target = nextId;
    _authorization = token;
    unawaited(_prepare(api, nextId, token));
  }

  Future<void> _prepare(Dio api, int id, CancelToken token) async {
    try {
      final response = await api.get<Map<String, dynamic>>(
        '/tracks/$id/stream',
        cancelToken: token,
      );
      if (token.isCancelled) return;
      final data = response.data!;
      final url = data['url'] as String;
      final expiry = DateTime.parse(data['expires_at'] as String);
      if (!expiry.isAfter(DateTime.now()) ||
          !Uri.parse(url).path.endsWith('/hls/$id/master.m3u8')) {
        return;
      }
      await _channel.invokeMethod<void>('prefetch', {
        'url': url,
        'scope': scope,
      });
    } catch (_) {
      if (!token.isCancelled) {
        _retryAfter = DateTime.now().add(const Duration(seconds: 15));
      }
    }
  }

  void cancel() {
    if (_target == null) return;
    _target = null;
    _retryAfter = null;
    _authorization?.cancel();
    _authorization = null;
    unawaited(_cancelNative());
  }

  Future<void> _cancelNative() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on PlatformException {
      // The engine may already be shutting down.
    } on MissingPluginException {
      // Direct playback still works without the cache integration.
    }
  }
}
