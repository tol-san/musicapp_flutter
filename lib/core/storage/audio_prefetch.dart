part of 'audio_cache.dart';

typedef _Segment = ({String path, double start, double end});

// Use actual durations, including the short final segment. Only accept the
// relative segment names emitted by our HLS transcoder.
List<_Segment> _playlist(String variant, Uint8List bytes) {
  final result = <_Segment>[];
  double time = 0;
  double? duration;
  for (final line in const LineSplitter().convert(
    utf8.decode(bytes, allowMalformed: true),
  )) {
    if (line.startsWith('#EXTINF:')) {
      duration = double.tryParse(line.substring(8).split(',').first);
    } else if (line.isNotEmpty && !line.startsWith('#')) {
      final path = '$variant/$line';
      if (duration == null ||
          !duration.isFinite ||
          duration <= 0 ||
          !AudioCache._resource.hasMatch(path) ||
          !path.endsWith('.ts')) {
        return const [];
      }
      result.add((path: path, start: time, end: time + duration));
      time += duration;
      duration = null;
    }
  }
  return result;
}

typedef _Job = ({_StreamRoute route, String path});

class _Prefetch {
  _Prefetch(this.current, this.api, this.storage, this.userId);
  final _StreamRoute current;
  final Dio api, storage;
  final int userId;
  final _running = <_Job, CancelToken>{};
  final _failed = <_Job, DateTime>{};
  final _queue = <_Job>[];
  int? _nextId;
  _StreamRoute? _next;
  int _position = 0;
  bool _stopped = false;

  void stop() {
    _stopped = true;
    _queue.clear();
    _cancelUnused();
  }

  void _cancelUnused() {
    for (final entry in _running.entries) {
      final job = entry.key;
      // Once the player joins a download it owns that request. Cancelling it
      // on buffering would force the player to restart the segment.
      if (!_queue.contains(job) &&
          !job.route.foreground.containsKey(job.path)) {
        entry.value.cancel();
      }
    }
  }

  void update(int position, int? nextId) {
    if (_stopped || current.expired) return;
    _position = position;
    if (_nextId != nextId) {
      _nextId = nextId;
      _next = null;
    }
    _queue.clear();
    final variant = current.variant;
    if (variant != null) {
      _window(current, variant, position, 60);
      final currentCount = _queue.length;
      if (nextId != null) {
        if (current.scope == '${Env.apiUrl}/$userId/$nextId') {
          _next = current;
        }
        if (_next == null || _next!.expired) {
          _queue.add((route: current, path: 'authorize/$nextId'));
        } else {
          _window(_next!, variant, 0, 30);
        }
        // Reserve the first slot for the current song and let the next one
        // start immediately in the second slot, even on short tracks.
        if (currentCount > 1 && _queue.length > currentCount) {
          _queue.insert(1, _queue.removeAt(currentCount));
        }
      }
    }
    _cancelUnused();
    _pump();
  }

  void _window(_StreamRoute route, String variant, int start, int length) {
    final segments = route.playlists[variant];
    if (segments == null) {
      _queue.add((route: route, path: '$variant/index.m3u8'));
      return;
    }
    for (final segment in segments) {
      if (segment.start >= start + length) break;
      if (segment.end <= start || route.ready.contains(segment.path)) continue;
      _queue.add((route: route, path: segment.path));
    }
  }

  void _pump() {
    if (_stopped || current.expired || current.foreground.isNotEmpty) return;
    for (final job in _queue) {
      if (_running.length >= 2) break;
      if (job.route.ready.contains(job.path) ||
          _running.containsKey(job) ||
          (_failed[job]?.isAfter(DateTime.now()) ?? false)) {
        continue;
      }
      final token = CancelToken();
      _running[job] = token;
      unawaited(_run(job, token));
    }
  }

  Future<void> _run(_Job job, CancelToken token) async {
    try {
      if (job.path.startsWith('authorize/')) {
        final id = _nextId!;
        final response = await api.get<Map<String, dynamic>>(
          '/tracks/$id/stream',
          cancelToken: token,
        );
        if (token.isCancelled || id != _nextId) return;
        final data = response.data!;
        final origin = Uri.parse(data['url'] as String);
        final expiry = DateTime.parse(data['expires_at'] as String);
        if (!origin.path.endsWith('/master.m3u8') ||
            !expiry.isAfter(DateTime.now())) {
          throw const FormatException('Unavailable stream');
        }
        _next = _StreamRoute(origin, expiry, '${Env.apiUrl}/$userId/$id');
      } else {
        await job.route.load(storage, job.path, token: token);
        if (job.path.endsWith('.ts') && !job.route.ready.contains(job.path)) {
          throw const FormatException('Uncacheable segment');
        }
      }
      _failed.remove(job);
    } catch (_) {
      // Speculative failures must never fail the player or spin on retries.
      if (!token.isCancelled) {
        _failed[job] = DateTime.now().add(const Duration(seconds: 15));
      }
    } finally {
      _running.remove(job);
      if (!_stopped) update(_position, _nextId);
    }
  }
}
