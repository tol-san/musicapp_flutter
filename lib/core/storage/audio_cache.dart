import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:path_provider/path_provider.dart';

import '../config/env.dart';

part 'android_audio_cache.dart';
part 'audio_prefetch.dart';

/// Android streams through Media3. Other native platforms retain the
/// loopback cache for relative VOD playlists.
class AudioCache {
  AudioCache(this._storage, this._userId);

  late final _android = Platform.isAndroid ? _AndroidAudioCache(_userId) : null;
  final Dio _storage;
  final int _userId;
  final _routes = <String, _StreamRoute>{};
  final _random = Random.secure();
  HttpServer? _server;
  Future<HttpServer>? _binding;
  bool _disposed = false;

  static final _resource = RegExp(
    r'^(master\.m3u8|(64|128|256)k/(index\.m3u8|segment_[0-9]{3,}\.ts))$',
  );

  Future<HttpServer> _bind() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    if (_disposed) {
      await server.close(force: true);
      throw const HttpException('Player disposed');
    }
    _server = server;
    server.listen(_serve);
    return server;
  }

  Future<String> stream(int id, String url, DateTime expires) async {
    final origin = Uri.parse(url);
    if (_disposed ||
        !origin.path.endsWith('/master.m3u8') ||
        !expires.isAfter(DateTime.now())) {
      return url;
    }
    final android = _android;
    if (android != null) return android.playbackUri(origin);
    try {
      final server = await (_binding ??= _bind());
      if (_disposed) return url;
      _routes.removeWhere((_, route) => route.expired);
      final key = base64Url.encode(
        List.generate(24, (_) => _random.nextInt(256)),
      );
      _routes[key] = _StreamRoute(
        origin,
        expires,
        '${Env.apiUrl}/$_userId/$id',
      );
      return 'http://127.0.0.1:${server.port}/$key/master.m3u8';
    } on Exception {
      _binding = null;
      return url;
    }
  }

  _Prefetch? _prefetch;

  void prefetch(String url, int? position, int? nextId, Dio api) {
    if (_disposed) return;
    final android = _android;
    if (android != null) {
      android.update(api, position == null ? null : nextId);
      return;
    }
    final uri = Uri.parse(url);
    if (uri.port != _server?.port || uri.pathSegments.length != 2) return;
    final route = _routes[uri.pathSegments.first];
    if (route == null) return;
    if (position == null || route.expired) {
      if (_prefetch?.current == route) {
        _prefetch?.stop();
        _prefetch = null;
      }
      return;
    }
    if (_prefetch?.current != route) {
      _prefetch?.stop();
      _prefetch = _Prefetch(route, api, _storage, _userId);
    }
    _prefetch!.update(position, nextId);
  }

  String? directUrl(String url) {
    final uri = Uri.parse(url);
    if (_android != null && uri.fragment == _android.scope) {
      return uri.removeFragment().toString();
    }
    if (_disposed ||
        uri.host != '127.0.0.1' ||
        uri.port != _server?.port ||
        uri.pathSegments.length != 2) {
      return null;
    }
    final route = _routes.remove(uri.pathSegments.first);
    if (route == null || route.expired) return null;
    return route.origin.toString();
  }

  Future<void> _serve(HttpRequest request) async {
    final response = request.response;
    try {
      final parts = request.uri.pathSegments;
      final route = parts.isEmpty ? null : _routes[parts.first];
      final path = parts.skip(1).join('/');
      if (route == null ||
          route.expired ||
          !_resource.hasMatch(path) ||
          (request.method != 'GET' && request.method != 'HEAD')) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final Uint8List bytes;
      try {
        if (path.endsWith('.ts')) route.variant = path.split('/').first;
        route.foreground.update(path, (count) => count + 1, ifAbsent: () => 1);
        try {
          bytes = await route.load(_storage, path);
        } finally {
          final remaining = route.foreground[path]! - 1;
          if (remaining == 0) {
            route.foreground.remove(path);
          } else {
            route.foreground[path] = remaining;
          }
          if (_prefetch?.current == route) _prefetch?._pump();
        }
      } catch (_) {
        response.statusCode = HttpStatus.badGateway;
        return;
      }
      if (_disposed || route.expired) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      response.headers.set(
        'Content-Type',
        path.endsWith('.ts') ? 'video/mp2t' : 'application/vnd.apple.mpegurl',
      );
      response.headers.set('Cache-Control', 'no-store');
      response.headers.set('Accept-Ranges', 'bytes');
      final range = request.headers.value('Range');
      var start = 0, end = bytes.length - 1;
      // Handle open-ended and suffix probes as well as explicit byte ranges.
      final match = range == null || request.method == 'HEAD'
          ? null
          : RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range.trim());
      if (match != null && (match[1]!.isNotEmpty || match[2]!.isNotEmpty)) {
        if (match[1]!.isEmpty) {
          final suffix = int.tryParse(match[2]!) ?? bytes.length;
          start = max(0, bytes.length - suffix);
        } else {
          start = int.tryParse(match[1]!) ?? bytes.length;
          end = min(end, int.tryParse(match[2]!) ?? end);
        }
        if (start > end) {
          response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
          response.headers.set('Content-Range', 'bytes */${bytes.length}');
          return;
        }
        response.statusCode = HttpStatus.partialContent;
        response.headers.set(
          'Content-Range',
          'bytes $start-$end/${bytes.length}',
        );
      }
      response.contentLength = end - start + 1;
      if (request.method == 'GET') {
        response.add(Uint8List.sublistView(bytes, start, end + 1));
      }
    } on IOException {
      // The player disconnected before the response was sent.
    } finally {
      try {
        await response.close();
      } on IOException {
        // A seek or track change can cancel the native player's request.
      }
    }
  }

  void dispose() {
    _disposed = true;
    _android?.cancel();
    _prefetch?.stop();
    _routes.clear();
    _server?.close(force: true);
  }
}

class _StreamRoute {
  _StreamRoute(this.origin, this.expires, this.scope);
  final Uri origin;
  final DateTime expires;
  final String scope;
  String? variant;
  final foreground = <String, int>{};
  final playlists = <String, List<_Segment>>{};
  final ready = <String>{};
  final _versions = <String, String>{};
  final _pending = <String, Future<Uint8List>>{};
  // AVPlayer can probe a playlist before requesting its body. These VOD
  // manifests are immutable for the lifetime of this authorized route.
  final _manifests = <String, Uint8List>{};

  bool get expired => !expires.isAfter(DateTime.now());

  Future<Uint8List> load(Dio storage, String path, {CancelToken? token}) async {
    final manifest = _manifests[path];
    if (manifest != null) return manifest;
    // Native playback can join a speculative request. If a seek cancelled it,
    // retry for the player instead of returning a playback error.
    try {
      return await (_pending[path] ??= _fetch(storage, path, token)
          .whenComplete(() {
            _pending.remove(path);
          }));
    } on DioException catch (e) {
      if (token != null || !CancelToken.isCancel(e)) rethrow;
      return load(storage, path);
    }
  }

  Future<Uint8List> _fetch(Dio storage, String path, CancelToken? token) async {
    // Fetch small manifests live. A changed playlist gives its audio a new key.
    // Expiring signatures are never written to disk.
    final variant = path.split('/').first;
    final version = _versions[variant];
    String? key;
    if (path.endsWith('.ts') && version != null) {
      key = sha256.convert(utf8.encode('$scope/$version/$path')).toString();
      final cached = await _segments.read(key);
      if (cached != null) {
        ready.add(path);
        return cached;
      }
    }
    final result = await storage.getUri<List<int>>(
      origin.resolve(path),
      cancelToken: token,
      options: Options(
        responseType: ResponseType.bytes,
        followRedirects: false,
      ),
    );
    final data = result.data;
    if (result.statusCode != 200 || data == null || data.isEmpty) {
      throw const FormatException('Incomplete HLS resource');
    }
    final bytes = data is Uint8List ? data : Uint8List.fromList(data);
    if (path.endsWith('.m3u8') && Platform.isIOS) {
      _manifests[path] = bytes;
    }
    if (path.endsWith('/index.m3u8')) {
      final hash = sha256.convert(bytes).toString();
      if (_versions[variant] != hash) {
        ready.removeWhere((name) => name.startsWith('$variant/'));
        _versions[variant] = hash;
        playlists[variant] = _playlist(variant, bytes);
      }
    } else if (key != null && bytes.first == 0x47 && bytes.length % 188 == 0) {
      // Only commit complete MPEG transport packets.
      _segments.save(key, bytes);
      ready.add(path);
    }
    return bytes;
  }
}

final _segments = _SegmentStore();

/// One application-wide LRU budget across accounts and playback sessions.
/// Modification times preserve recency across restarts. Indexing runs once,
/// off the playback path, and only writes/evictions need to be serialized.
class _SegmentStore {
  static const _limit = 500 * 1000 * 1000;
  late final Future<Directory> _directory = _open();
  final _sizes = <String, int>{};
  final _saving = <String, Uint8List>{};
  int _total = 0;
  Future<void> _writes = Future.value();
  bool _indexed = false;

  Future<Directory> _open() async {
    final cache = await getTemporaryDirectory();
    return Directory('${cache.path}/audio_v1').create(recursive: true);
  }

  Future<void> _index() async {
    final dir = await _directory;
    final files = <({String path, FileStat stat})>[];
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is! File) continue;
      if (entry.path.endsWith('.part')) {
        await entry.delete();
      } else if (entry.path.endsWith('.ts')) {
        files.add((path: entry.path, stat: await entry.stat()));
      }
    }
    files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
    _sizes.clear();
    _total = 0;
    for (final file in files) {
      _sizes[file.path] = file.stat.size;
      _total += file.stat.size;
    }
    _indexed = true;
  }

  Future<Uint8List?> read(String key) async {
    // A player request may arrive while a prefetched file is still being
    // indexed or written. Reuse those bytes until the atomic rename finishes.
    final pending = _saving[key];
    if (pending != null) return pending;
    try {
      final file = File('${(await _directory).path}/$key.ts');
      if (!await file.exists()) return null;
      final data = await file.readAsBytes();
      if (data.isEmpty || data.first != 0x47 || data.length % 188 != 0) {
        return null;
      }
      final size = _sizes.remove(file.path);
      if (size != null) _sizes[file.path] = size;
      // A metadata update must not delay or invalidate a successful read.
      unawaited(
        file
            .setLastModified(DateTime.now())
            .then<void>((_) {}, onError: (Object _) {}),
      );
      return data;
    } catch (_) {
      return null;
    }
  }

  void save(String key, Uint8List data) {
    if (data.length > _limit || _saving.containsKey(key)) return;
    _saving[key] = data;
    _writes = _writes
        .then((_) async {
          if (!_indexed) await _index();
          final dir = await _directory;
          final path = '${dir.path}/$key.ts';
          while (_total + data.length > _limit && _sizes.isNotEmpty) {
            final oldest = _sizes.keys.first;
            final file = File(oldest);
            if (await file.exists()) await file.delete();
            _total -= _sizes.remove(oldest)!;
          }
          final temp = File('$path.part');
          await temp.writeAsBytes(data);
          await temp.rename(path);
          _total -= _sizes.remove(path) ?? 0;
          _sizes[path] = data.length;
          _total += data.length;
        })
        .catchError((Object _) {
          // Reconcile any partial writes or externally removed files next time.
          _indexed = false;
        })
        .whenComplete(() {
          _saving.remove(key);
        });
  }
}
