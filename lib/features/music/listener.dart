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

class _Player extends ChangeNotifier {
  _Player.preview()
    : api = null,
      tracks = [],
      queue = _songs,
      seconds = 144,
      playing = true;
  _Player.live(this.api, this.tracks, this.audio)
    : queue = tracks.map(_entry).toList(),
      seconds = 0,
      playing = false {
    for (final (i, t) in tracks.indexed) {
      if (t.liked) favorites.add(i);
    }
  }
  final MusicApi? api;
  final List<Track> tracks;
  final List<_Entry> queue;
  AudioPlayer? audio;
  final subscriptions = <StreamSubscription<dynamic>>[];
  final favorites = <int>{};
  final listened = Stopwatch();
  int index = 0, seconds, generation = 0;
  bool playing,
      busy = false,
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
  int? _shuffleIndex;

  int get _upNext {
    if (!shuffle || queue.length < 2) return (index + 1) % queue.length;
    // Keep the choice stable from prefetch through the actual transition.
    return _shuffleIndex ??=
        (index + 1 + math.Random().nextInt(queue.length - 1)) % queue.length;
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
    final nearEnd = duration - seconds <= 45 && tracks[index].seconds != null;
    update(seconds, nearEnd ? tracks[repeat ? index : _upNext].id : null);
  }

  void _stopPrefetch() {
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
    listened.stop();
    _stopPrefetch();
    playing = busy = loaded = false;
    error = 'Playback failed · Tap play to retry';
    notifyListeners();
  }

  void connect() {
    final supplied = audio;
    final engine = audio ??= createMusicPlayer();
    final positions =
        supplied?.positionStream ??
        engine.createPositionStream(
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
      if (!busy) select(index);
      return;
    }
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
    _updatePrefetch();
    try {
      while (_queuedSeek != null && ticket == generation && !disposed) {
        final target = _queuedSeek!;
        _queuedSeek = null;
        await audio!.seek(target);
      }
    } catch (_) {
      fail(ticket);
    } finally {
      if (ticket == generation && !disposed) {
        _seeking = false;
        _updatePrefetch();
      }
    }
  }

  Future<void> select(int value) async {
    _stopPrefetch();
    _shuffleIndex = null;
    final ticket = ++generation;
    index = value % queue.length;
    _seeking = false;
    _queuedSeek = null;
    seconds = 0;
    progress.value = 0;
    if (api == null) {
      playing = true;
      notifyListeners();
      return;
    }
    listened
      ..stop()
      ..reset();
    loaded = playing = reported = false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (subscriptions.isEmpty) connect();
      await audio!.pause();
      if (disposed || ticket != generation) return;
      final prefetch = await api!.loadStream(
        tracks[index].id,
        audio!.setUrl,
        () => !disposed && ticket == generation,
      );
      if (disposed || ticket != generation) return;
      _prefetch = prefetch;
      loaded = true;
      busy = false;
      notifyListeners();
      await audio!.play();
    } catch (_) {
      fail(ticket);
    }
  }

  void playOrPause(int i) {
    if (i == index) {
      togglePlaying();
    } else {
      select(i);
    }
  }

  void previous() => select(index - 1);
  void next() => select(_upNext);

  @override
  void dispose() {
    _stopPrefetch();
    disposed = true;
    generation++;
    for (final sub in subscriptions) {
      sub.cancel();
    }
    progress.dispose();
    audio?.dispose();
    super.dispose();
  }
}

void _open(BuildContext context, _Player player) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _NowPlaying(player),
    ),
  );
}

class _Library extends StatelessWidget {
  const _Library(this.player, this.sections);
  final Map<String, List<int>> sections;
  final _Player player;
  @override
  Widget build(BuildContext context) {
    void play(int i) {
      player.select(i);
      _open(context, player);
    }

    final indexById = {for (final (i, t) in player.tracks.indexed) t.id: i};
    List<int> indices(String key) => [
      for (final id in sections[key] ?? <int>[])
        if (indexById.containsKey(id)) indexById[id]!,
    ];
    Widget shelf(String title, List<int> ids) => _Section(
      title,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: _inset,
        child: Row(
          spacing: 12,
          children: [
            for (final i in ids)
              InkWell(
                onTap: () => play(i),
                child: SizedBox(
                  width: 122,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      _Art(player.queue[i].$1, 122),
                      _Labels(player.queue[i].$2, player.queue[i].$3),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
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
    initialScrollOffset: math.max(0, widget.player.index - 2) * 72.0,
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
          'Queue · ${player.queue.length}',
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
            itemCount: player.queue.length,
            itemBuilder: (context, i) {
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
    if (current && player.busy && !player.loaded) {
      return const SizedBox.square(
        dimension: 48,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: _purple),
          ),
        ),
      );
    }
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
