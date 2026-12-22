part of 'home_page.dart';

const _covers = [
  'vinyl',
  'drive',
  'neon',
  'sunset',
  'flowers',
  'guitar',
  'stage',
  'ocean',
  'city',
  'dance',
  'forest',
  'pop',
];
Widget _cover(String id) {
  if (id.startsWith('https://') || id.startsWith('http://')) {
    return ExcludeSemantics(
      child: CachedNetworkImage(
        imageUrl: id,
        useOldImageOnUrlChange: true,
        fadeInDuration: const Duration(milliseconds: 200),
        fadeOutDuration: const Duration(milliseconds: 160),
        cacheManager: coverCache,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => _cover('vinyl'),
      ),
    );
  }
  return Image.asset(
    'assets/images/home/$id.jpg',
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  );
}

_Entry _entry(Track song) {
  final split = song.title.indexOf(' - ');
  final art = song.cover?.isNotEmpty == true
      ? song.cover!
      : _covers[song.id % _covers.length];
  if (split > 0 && split + 3 < song.title.length) {
    return (
      art,
      song.title.substring(split + 3),
      song.title.substring(0, split),
    );
  }
  return (art, song.title, song.artist);
}

// Keep the native decoder and HLS playlist ready, not just the segment files.
class _Standby {
  _Standby(this.engine);
  final AudioPlayer engine;
  late final Future<void> preparation;
  Prefetch? prefetch;
  DateTime? expires;
  bool preparing = true;
  bool retired = false;

  bool usable(int length) =>
      !retired &&
      !preparing &&
      engine.processingState == ProcessingState.ready &&
      expires?.isAfter(DateTime.now().add(Duration(seconds: length + 30))) ==
          true;

  void retire() {
    if (retired) return;
    retired = true;
    unawaited(engine.dispose());
  }
}

class _Player extends ChangeNotifier {
  _Player.preview()
    : _externalPlayer = false,
      api = null,
      tracks = [],
      queue = _songs,
      seconds = 144,
      playing = true;
  _Player.live(this.api, List<Track> tracks, this.audio)
    : tracks = List.of(tracks),
      _externalPlayer = audio != null,
      queue = tracks.map(_entry).toList(),
      seconds = 0,
      playing = false {
    api!.albumPreviews.addListener(_refreshAlbumArt);
    _refreshAlbumArt();
    for (final (i, t) in tracks.indexed) {
      if (t.liked) favorites.add(i);
    }
  }
  void _refreshAlbumArt() {
    final previews = api!.albumPreviews.value;
    for (final (i, track) in tracks.indexed) {
      final album = track.album;
      if (album == null ||
          (track.cover != null && track.cover != album.cover)) {
        continue; // Keep track-specific artwork.
      }
      final (_, title, artist) = queue[i];
      queue[i] = (previews[album.id]?.url ?? _entry(track).$1, title, artist);
    }
    notifyListeners();
  }

  final bool _externalPlayer;
  final MusicApi? api;
  final List<Track> tracks;
  final List<_Entry> queue;
  AudioPlayer? audio;
  // just_audio creates a timer for each custom position stream. Reuse it
  // whenever the same player moves back from standby.
  final _positions = Expando<Stream<Duration>>();
  final _standby = <int, _Standby>{};
  final _failedPreparation = <int>{};
  bool busy = false;
  final subscriptions = <StreamSubscription<dynamic>>[];
  final favorites = <int>{};
  final listened = Stopwatch();
  int index = 0, seconds, generation = 0;
  int timelineGeneration = 0;
  int? _pendingIndex;
  int? _retryIndex;
  int get _cursor => _pendingIndex ?? index;
  bool playing,
      shuffle = false,
      repeat = false,
      loaded = false,
      disposed = false,
      reported = false;
  String? error;
  // Progress changes should repaint only the two progress bars.
  late final progress = ValueNotifier<double>(seconds.toDouble());
  Duration? _queuedSeek;
  bool _seeking = false;
  Prefetch? _prefetch;
  DateTime? _sourceExpiry;
  Timer? _stallTimer;
  int? _shuffleIndex;

  int? albumId;
  List<int>? _albumOrder;
  int get orderLength => _albumOrder?.length ?? queue.length;
  int atPosition(int position) => _albumOrder?[position] ?? position;
  int get position => _albumOrder?.indexOf(_cursor) ?? _cursor;
  int get _previous => atPosition((position - 1) % orderLength);
  int get _upNext {
    if (!shuffle || orderLength < 2) {
      return atPosition((position + 1) % orderLength);
    }
    return _shuffleIndex ??= atPosition(
      (position + 1 + math.Random().nextInt(orderLength - 1)) % orderLength,
    );
  }

  void playAlbum(
    int id,
    List<Track> songs,
    int start, {
    bool shuffled = false,
  }) {
    final indices = {for (final (i, t) in tracks.indexed) t.id: i};
    _albumOrder = [
      for (final song in songs)
        indices.putIfAbsent(song.id, () {
          final i = tracks.length;
          tracks.add(song);
          queue.add(_entry(song));
          if (song.liked) favorites.add(i);
          return i;
        }),
    ];
    albumId = id;
    shuffle = shuffled;
    repeat = false;
    select(atPosition(shuffled ? math.Random().nextInt(songs.length) : start));
  }

  void leaveAlbum() {
    if (_albumOrder == null) return;
    _albumOrder = null;
    albumId = null;
    shuffle = false;
    _shuffleIndex = null;
  }

  void _pruneStandby(Set<int> keep) {
    _standby.removeWhere((i, slot) {
      if (keep.contains(i)) return false;
      slot.retire();
      return true;
    });
  }

  void _prepareNeighbours() {
    final wanted = {_upNext, _previous}..remove(index);
    _pruneStandby(wanted);
    if (_standby.values.any((slot) => slot.preparing)) return;
    for (final i in wanted) {
      if (_failedPreparation.contains(i)) continue;
      final existing = _standby[i];
      if (existing != null && existing.usable(tracks[i].seconds ?? 900)) {
        continue;
      }
      existing?.retire();
      final slot = _Standby(createMusicPlayer());
      _standby[i] = slot;
      slot.preparation = _prepare(i, slot);
      break; // Avoid starting both neighbouring streams at the same time.
    }
  }

  Future<void> _prepare(int i, _Standby slot) async {
    bool current() => !disposed && !slot.retired && _standby[i] == slot;
    try {
      final id = tracks[i].id;
      final details = await api!.streamDetails(id);
      if (!current()) return;
      slot.expires = details.expires;
      slot.prefetch = await api!.loadStream(
        id,
        slot.engine.setUrl,
        current,
        preparedUrl: details.url,
      );
      if (!current()) return;
      slot.preparing = false;
      if (slot.usable(tracks[i].seconds ?? 900)) return;
    } catch (_) {
      // A failed speculative load must never interrupt the active player.
      if (!current()) return;
    }
    _failedPreparation.add(i);
    _standby.remove(i);
    slot.retire();
  }

  Future<void> _rewind(int i, _Standby slot) async {
    try {
      await slot.engine.seek(Duration.zero).timeout(const Duration(seconds: 8));
      slot.preparing = false;
    } catch (_) {
      if (_standby[i] == slot) _standby.remove(i);
      slot.retire();
    }
  }

  void _updatePrefetch() {
    final update = _prefetch;
    if (update == null) return;
    if (!loaded || !playing || busy || _seeking || !listened.isRunning) {
      update(null, null);
      return;
    }
    // Leave the connection to the native player while it fills its buffer.
    final buffered = audio!.bufferedPosition.inSeconds;
    if (buffered < duration - 1 && buffered - seconds < 8) {
      update(null, null);
      return;
    }
    if (!_externalPlayer && _tail == null) _prepareNeighbours();
    final nearEnd = duration - seconds <= 45 && tracks[index].seconds != null;
    final nextIndex = repeat ? index : _upNext;
    // A prepared native player already buffers its own intro.
    update(
      seconds,
      nearEnd && !_standby.containsKey(nextIndex) ? tracks[nextIndex].id : null,
    );
  }

  void _watchIOSBuffer() {
    if (!usesIOSPlayer) return;
    if (!playing || !busy || _seeking || _prefetch == null) {
      _stallTimer?.cancel();
      _stallTimer = null;
      return;
    }
    final ticket = generation;
    _stallTimer ??= Timer(const Duration(seconds: 15), () {
      if (loaded && playing && busy && !_seeking) fail(ticket);
    });
  }

  void _stopPrefetch() {
    _stallTimer?.cancel();
    _stallTimer = null;
    _prefetch?.call(null, null);
    _prefetch = null;
  }

  _Entry get track => queue[index];
  int get duration => api == null
      ? const [204, 243, 209, 215][index]
      : math.max(1, tracks[index].seconds ?? 1);
  bool get liked => favorites.contains(index);
  void toggleShuffle() {
    shuffle = !shuffle;
    _shuffleIndex = null;
    _updatePrefetch();
    notifyListeners();
  }

  void toggleRepeat() {
    repeat = !repeat;
    _updatePrefetch();
    notifyListeners();
  }

  Future<void> toggleLike() async {
    final i = index;
    if (!favorites.remove(i)) favorites.add(i);
    final desired = favorites.contains(i);
    notifyListeners();
    if (api == null) return;
    try {
      await api!.like(tracks[i].id, desired);
    } catch (_) {
      if (disposed || favorites.contains(i) != desired) return;
      if (desired) {
        favorites.remove(i);
      } else {
        favorites.add(i);
      }
      notifyListeners();
    }
  }

  void fail(int ticket) {
    if (disposed || generation != ticket) return;
    _endFade();
    if (usesIOSPlayer && loaded && _prefetch != null) {
      unawaited(_recoverIOS());
      return;
    }
    listened.stop();
    _stopPrefetch();
    _retryIndex = _pendingIndex;
    _pendingIndex = null;
    playing = busy = loaded = false;
    error = 'Playback failed · Tap play to retry';
    notifyListeners();
  }

  // A cached HLS item may fail after opening, including after a long pause
  // that outlives its signed URL. Recover once without restarting the song.
  Future<void> _recoverIOS() async {
    final ticket = ++generation;
    _playOnReady = playing;
    final target = Duration(milliseconds: (progress.value * 1000).round());
    final engine = audio!;
    _stopPrefetch(); // Direct playback cannot re-enter this recovery path.
    listened.stop();
    _seeking = false;
    _queuedSeek = null;
    loaded = playing = false;
    busy = true;
    notifyListeners();
    try {
      await engine.pause();
      if (disposed || ticket != generation) return;
      final url = await api!.freshDirectStream(tracks[index].id);
      if (disposed || ticket != generation) return;
      await engine
          .setUrl(url, initialPosition: target)
          .timeout(const Duration(seconds: 25));
      if (disposed || ticket != generation) return;
      loaded = true;
      busy = false;
      notifyListeners();
      if (_playOnReady) await engine.play();
    } catch (_) {
      fail(ticket);
    }
  }

  void connect() {
    final engine = audio ??= createMusicPlayer();
    final positions = _externalPlayer
        ? engine.positionStream
        : _positions[engine] ??= engine.createPositionStream(
            minPeriod: const Duration(milliseconds: 50),
            maxPeriod: const Duration(milliseconds: 50),
          );
    subscriptions.add(
      engine.playerStateStream.listen((state) {
        if (disposed || !loaded) return;
        if (state.processingState == ProcessingState.completed) {
          listened.stop();
          if (repeat) {
            select(index);
          } else {
            next();
          }
          return;
        }
        playing = state.playing;
        busy = state.processingState == ProcessingState.buffering;
        _watchIOSBuffer();
        if (playing && state.processingState == ProcessingState.ready) {
          listened.start();
        } else {
          listened.stop();
        }
        _updatePrefetch();
        notifyListeners();
      }),
    );
    subscriptions.add(
      positions.listen((position) {
        if (disposed || !loaded || _seeking) return;
        progress.value = (position.inMilliseconds / 1000)
            .clamp(0.0, duration.toDouble())
            .toDouble();
        final value = progress.value.floor();
        if (!reported &&
            listened.elapsed.inSeconds >= math.min(30, (duration + 1) ~/ 2)) {
          reported = true;
          unawaited(
            api!
                .reportPlay(tracks[index].id, listened.elapsed.inSeconds)
                .catchError((Object _) {}),
          );
        }
        if (value != seconds) {
          seconds = value;
          _updatePrefetch();
        }
        // Start the normal handoff just before the native end event, only
        // when the adjacent source is ready and duration is known precisely.
        if (!_externalPlayer && playing && !busy && !repeat && _tail == null) {
          final end = engine.duration;
          if (end != null &&
              end > const Duration(seconds: 1) &&
              position < end &&
              (end - position).inMilliseconds <= _fadeMs) {
            final target = _upNext;
            if (_standby[target]?.usable(tracks[target].seconds ?? 900) ==
                true) {
              unawaited(select(target));
            }
          }
        }
      }),
    );
    subscriptions.add(
      engine.errorStream.listen((_) {
        if (loaded) fail(generation);
      }),
    );
  }

  void togglePlaying() {
    if (api == null) {
      playing = !playing;
      notifyListeners();
      return;
    }
    if (!loaded) {
      if (!busy) {
        select(_retryIndex ?? index);
      } else {
        playing = _playOnReady = !_playOnReady;
        if (!playing && audio != null) unawaited(audio!.pause());
        notifyListeners();
      }
      return;
    }
    _endFade();
    control(playing ? audio!.pause : audio!.play);
  }

  Future<void> control(Future<void> Function() action) async {
    final ticket = generation;
    try {
      await action();
    } catch (_) {
      fail(ticket);
    }
  }

  Future<void> seek(double value) async {
    if (disposed || (api != null && !loaded)) return;
    progress.value = value;
    seconds = value.floor();
    if (audio == null) return;
    // Rapid taps replace the waiting target without overlapping native seeks.
    _queuedSeek = Duration(milliseconds: (value * 1000).round());
    if (_seeking) return;
    final ticket = generation;
    _seeking = true;
    _stallTimer?.cancel();
    _stallTimer = null;
    _updatePrefetch();
    try {
      while (_queuedSeek != null && ticket == generation && !disposed) {
        final target = _queuedSeek!;
        _queuedSeek = null;
        final seek = audio!.seek(target);
        if (usesIOSPlayer && _prefetch != null) {
          await seek.timeout(const Duration(seconds: 12));
        } else {
          await seek;
        }
      }
    } catch (_) {
      fail(ticket);
    } finally {
      if (ticket == generation && !disposed) {
        _seeking = false;
        musicService?._sync(this);
        _watchIOSBuffer();
        _updatePrefetch();
      }
    }
  }

  static const _fadeMs = 320;

  // Never leave a previous fade running after another skip or a pause.
  AudioPlayer? _tail;
  AudioPlayer? _opening;
  bool _playOnReady = false;

  void _endFade() {
    final old = _tail;
    if (old == null) return;
    _tail = null;
    unawaited(old.dispose());
    unawaited(audio!.setVolume(1));
  }

  Future<void> _handoff(
    AudioPlayer old,
    int ticket,
    int oldIndex,
    Prefetch? oldPrefetch,
    DateTime? oldExpiry,
    bool fade,
  ) async {
    final incoming = audio!;
    bool current() => !disposed && ticket == generation && _tail == old;
    try {
      if (fade) {
        // Equal-power envelopes avoid a dip in loudness at the midpoint.
        final elapsed = Stopwatch()..start();
        while (current()) {
          final t = math.min(1.0, elapsed.elapsedMilliseconds / _fadeMs);
          await Future.wait([
            old.setVolume(math.cos(t * math.pi / 2)),
            incoming.setVolume(math.sin(t * math.pi / 2)),
          ]);
          if (t >= 1) break;
          await Future<void>.delayed(const Duration(milliseconds: 16));
        }
      }
      if (!current()) return;
      await old.pause();
      if (!current()) return;
      await old.setVolume(1);
      if (!current()) return;
      _tail = null;
      final neighbours = {_upNext, _previous}..remove(index);
      if (oldPrefetch != null &&
          oldExpiry != null &&
          neighbours.contains(oldIndex)) {
        final back = _Standby(old)
          ..prefetch = oldPrefetch
          ..expires = oldExpiry;
        _standby.remove(oldIndex)?.retire();
        _standby[oldIndex] = back;
        back.preparation = _rewind(oldIndex, back);
      } else {
        await old.dispose();
      }
    } catch (_) {
      if (current()) _endFade();
    }
  }

  Future<void> select(int value) async {
    _endFade();
    final opening = _opening;
    _opening = null;
    if (opening != null) unawaited(opening.dispose());
    final previousIndex = index;
    final previousPrefetch = loaded ? _prefetch : null;
    final previousExpiry = _sourceExpiry;
    _sourceExpiry = null;
    _stopPrefetch();
    _shuffleIndex = null;
    final ticket = ++generation;
    bool current() => !disposed && ticket == generation;
    final target = value % queue.length;
    _pendingIndex = target;
    _retryIndex = null;
    _seeking = false;
    _queuedSeek = null;
    void publishTrack() {
      index = target;
      _pendingIndex = null;
      timelineGeneration++;
      seconds = 0;
      progress.value = 0;
    }

    if (api == null) {
      publishTrack();
      playing = true;
      notifyListeners();
      return;
    }
    musicService?._attach(this);
    listened
      ..stop()
      ..reset();
    loaded = reported = false;
    _playOnReady = playing = true;
    _failedPreparation.clear();
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (subscriptions.isEmpty) connect();
      final old = audio!;
      final id = tracks[target].id;
      final slot = _standby[target];
      // Keep the current source audible while checking access and preparing
      // the replacement. Only the most recent selection may take over.
      if (slot != null) {
        await Future.wait<void>([
          api!.freshDirectStream(id).then<void>((_) {}),
          if (slot.preparing)
            slot.preparation.timeout(
              const Duration(milliseconds: 600),
              onTimeout: () {},
            ),
        ]);
        if (!current()) return;
      }
      final AudioPlayer incoming;
      final Prefetch? prefetch;
      if (slot != null && slot.usable(tracks[target].seconds ?? 900)) {
        _standby.remove(target);
        incoming = _opening = slot.engine;
        prefetch = slot.prefetch;
        _sourceExpiry = slot.expires;
      } else {
        _pruneStandby({});
        if (!_externalPlayer && old.playing) {
          incoming = _opening = createMusicPlayer();
        } else {
          incoming = old;
          await old.pause();
          if (!current()) return;
        }
        final details = _externalPlayer ? null : await api!.streamDetails(id);
        if (!current()) return;
        _sourceExpiry = details?.expires;
        prefetch = await api!.loadStream(
          id,
          incoming.setUrl,
          current,
          preparedUrl: details?.url,
        );
      }
      if (!current()) return;
      final switching = incoming != old;
      final fade =
          switching &&
          old.playing &&
          old.processingState == ProcessingState.ready &&
          _playOnReady;
      if (switching) {
        await incoming.setVolume(fade ? 0 : 1);
        if (!current()) return;
        for (final sub in subscriptions) {
          unawaited(sub.cancel());
        }
        subscriptions.clear();
        _tail = old;
        _opening = null;
        audio = incoming;
        connect();
      }
      // Keep the previous metadata and timeline until the new source is
      // prepared and playback is starting. Superseded skips never reach here.
      if (_playOnReady) unawaited(control(incoming.play));
      publishTrack();
      if (switching) _pruneStandby({_upNext, _previous});
      _prefetch = prefetch;
      loaded = true;
      busy = false;
      playing = _playOnReady;
      notifyListeners();
      if (switching) {
        await _handoff(
          old,
          ticket,
          previousIndex,
          previousPrefetch,
          previousExpiry,
          fade,
        );
      }
    } catch (_) {
      if (!current()) return;
      final failed = _opening;
      _opening = null;
      if (failed != null) unawaited(failed.dispose());
      unawaited(audio!.pause());
      fail(ticket);
    }
  }

  void playOrPause(int i) {
    if (_albumOrder?.contains(i) == false) leaveAlbum();
    if (i == index) {
      togglePlaying();
    } else {
      select(i);
    }
  }

  void previous() => select(_previous);
  void next() => select(_upNext);

  void stopPlayback() {
    musicService?._detach(this);
    generation++;
    listened.stop();
    _stopPrefetch();
    _tail?.dispose();
    _opening?.dispose();
    _pruneStandby({});
    _tail = _opening = null;
    for (final sub in subscriptions) {
      sub.cancel();
    }
    subscriptions.clear();
    audio?.dispose();
    audio = null;
    _pendingIndex = _retryIndex = null;
    _queuedSeek = null;
    loaded = playing = busy = _playOnReady = _seeking = false;
    seconds = 0;
    if (!disposed) {
      progress.value = 0;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    api?.albumPreviews.removeListener(_refreshAlbumArt);
    disposed = true;
    stopPlayback();
    progress.dispose();
    super.dispose();
  }
}

void _open(BuildContext context, _Player player) {
  final instant = MediaQuery.disableAnimationsOf(context);
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: instant
          ? Duration.zero
          : const Duration(milliseconds: 360),
      reverseTransitionDuration: instant
          ? Duration.zero
          : const Duration(milliseconds: 300),
      pageBuilder: (_, _, _) => _NowPlaying(player),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
        child: child,
      ),
    ),
  );
}

class _LibraryShelf extends StatelessWidget {
  const _LibraryShelf(this.entries, this.onTap, {this.artBuilder});
  final Widget Function(int, String)? artBuilder;
  final List<_Entry> entries;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: _inset,
    child: Row(
      spacing: 12,
      children: [
        for (final (i, (art, title, artist)) in entries.indexed)
          InkWell(
            onTap: () => onTap(i),
            child: SizedBox(
              width: 122,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  artBuilder?.call(i, art) ?? _Art(art, 122),
                  _Labels(title, artist),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _Library extends StatelessWidget {
  const _Library(this.player, this.sections, this.albums);
  final List<Release> albums;
  final Map<String, List<int>> sections;
  final _Player player;
  @override
  Widget build(BuildContext context) {
    void play(int i) {
      player.leaveAlbum();
      player.select(i);
      _open(context, player);
    }

    final indexById = {for (final (i, t) in player.tracks.indexed) t.id: i};
    List<int> indices(String key) => [
      for (final id in sections[key] ?? <int>[])
        if (indexById.containsKey(id)) indexById[id]!,
    ];
    void openAlbum(Release album) {
      final theme = Theme.of(context);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Theme(data: theme, child: _AlbumPage(album, player)),
        ),
      );
    }

    Widget shelf(String title, List<int> ids) => _Section(
      title,
      _LibraryShelf([
        for (final i in ids) player.queue[i],
      ], (i) => play(ids[i])),
    );
    final recent = indices('recently_played');
    final (art, title, artist) = player.queue.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recent.isNotEmpty) shelf('Recently Played', recent),
        _Section(
          'New Release',
          Padding(
            padding: _inset,
            child: Material(
              color: _purple,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => play(0),
                child: SizedBox(
                  height: 144,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: SizedBox.expand(child: _cover(art)),
                      ),
                      Expanded(
                        flex: 3,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  height: 1.2,
                                  fontWeight: _bold,
                                  color: _white,
                                ),
                              ),
                              Text(
                                artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white70,
                                ),
                              ),
                              const Spacer(),
                              const Align(
                                alignment: Alignment.centerRight,
                                child: Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: _white,
                                  size: 36,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (albums.isNotEmpty)
          _Section(
            'Albums',
            _LibraryShelf(
              [
                for (final album in albums)
                  (
                    album.cover?.isNotEmpty == true ? album.cover! : 'vinyl',
                    album.title,
                    album.artist ?? 'Album',
                  ),
              ],
              (i) => openAlbum(albums[i]),
              artBuilder: (i, art) {
                final album = albums[i];
                final preview = player.api!.albumPreviews.value[album.id];
                if (preview == null) return _Art(art, 122);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    preview.bytes,
                    width: 122,
                    height: 122,
                    fit: BoxFit.cover,
                    cacheWidth: 384,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => _Art(preview.url, 122),
                  ),
                );
              },
            ),
          ),
        if (player.queue.length > 1)
          shelf(
            'More New Releases',
            List.generate(math.min(player.queue.length - 1, 8), (i) => i + 1),
          ),
        if (indices('top_tracks').isNotEmpty)
          shelf('Your Most Played', indices('top_tracks')),
        if (indices('trending').isNotEmpty)
          shelf('Trending', indices('trending')),
        _Section(
          'All Songs',
          ListenableBuilder(
            listenable: player,
            builder: (context, _) => Column(
              children: [
                for (final (i, (art, title, artist)) in player.queue.indexed)
                  ListTile(
                    contentPadding: _inset,
                    leading: _Art(art, 48),
                    title: _Labels(title, artist),
                    trailing: _SongControl(player, i),
                    onTap: () => player.playOrPause(i),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Queue extends StatefulWidget {
  const _Queue(this.player);
  final _Player player;
  @override
  State<_Queue> createState() => _QueueState();
}

class _QueueState extends State<_Queue> {
  late final scroll = ScrollController(
    initialScrollOffset: math.max(0, widget.player.position - 2) * 72.0,
  );
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    return Scaffold(
      backgroundColor: const Color(0xfff6fbfe),
      appBar: AppBar(
        backgroundColor: const Color(0xfff6fbfe),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Close queue',
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Queue · ${player.orderLength}',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 19,
            fontWeight: _bold,
            color: _ink,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: player,
          builder: (context, _) => ListView.builder(
            controller: scroll,
            itemExtent: 72,
            itemCount: player.orderLength,
            itemBuilder: (context, position) {
              final i = player.atPosition(position);
              final (art, title, artist) = player.queue[i];
              final current = i == player.index;
              return ListTile(
                leading: _Art(art, 46),
                selected: current,
                selectedColor: _purple,
                selectedTileColor: const Color(0xffefe4fa),
                title: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    fontWeight: _bold,
                  ),
                ),
                subtitle: Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 13),
                ),
                trailing: current ? _SongControl(player, i) : null,
                onTap: () => player.playOrPause(i),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SongControl extends StatelessWidget {
  const _SongControl(this.player, this.index);
  final _Player player;
  final int index;

  @override
  Widget build(BuildContext context) {
    final current = player.index == index;
    final playing = current && player.playing;
    return IconButton(
      tooltip: playing ? 'Pause' : 'Play',
      color: _purple,
      iconSize: 28,
      icon: Icon(
        playing
            ? Icons.pause_circle_outline_rounded
            : Icons.play_circle_outline_rounded,
      ),
      onPressed: () => player.playOrPause(index),
    );
  }
}
