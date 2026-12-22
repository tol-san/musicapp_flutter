part of 'home_page.dart';

String _time(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class _NowPlaying extends StatelessWidget {
  const _NowPlaying(this.player);
  final _Player player;

  void showQueue(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _Queue(player),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme
          .apply(fontFamily: 'Poppins', bodyColor: _ink, displayColor: _ink),
    ),
    child: Scaffold(
      backgroundColor: const Color(0xfff6fbfe),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final bottom = MediaQuery.paddingOf(context).bottom;
            final height = math.max(490.0, box.maxHeight - bottom);
            final compact = height < 650;
            final header = compact ? 74.0 : 90.0;
            final panel = height - header;
            final diameter = math.min(
              420.0,
              math.min(box.maxWidth * .875, panel * .505),
            );
            return SingleChildScrollView(
              child: ListenableBuilder(
                listenable: player,
                builder: (context, _) {
                  final (_, title, artist) = player.track;
                  return Column(
                    children: [
                      SizedBox(
                        height: header,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Back',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  size: 24,
                                  color: _ink,
                                ),
                              ),
                              Expanded(
                                child: _SongDetails(
                                  player.index,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PlayerTitle(title, compact: compact),
                                      Text(
                                        player.error ?? artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: player.liked ? 'Unlike' : 'Like',
                                onPressed: player.toggleLike,
                                icon: Icon(
                                  player.liked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: const Color(0xfff34150),
                                  size: 25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        height: panel + bottom,
                        width: double.infinity,
                        padding: EdgeInsets.only(bottom: bottom),
                        decoration: BoxDecoration(
                          color: const Color(0xffad83ca),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(compact ? 42 : 60),
                          ),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Column(
                              children: [
                                const Spacer(flex: 4),
                                _SpinningCover(player, diameter),
                                const Spacer(flex: 3),
                                _Timeline(
                                  player,
                                  generation: player.timelineGeneration,
                                ),
                                const Spacer(flex: 4),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: box.maxWidth < 350 ? 6 : 13,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _Control(
                                        'Repeat',
                                        Icons.repeat_rounded,
                                        player.toggleRepeat,
                                        active: player.repeat,
                                      ),
                                      _Control(
                                        'Previous',
                                        Icons.skip_previous_rounded,
                                        player.previous,
                                        size: 34,
                                      ),
                                      IconButton.filled(
                                        tooltip: player.playing
                                            ? 'Pause'
                                            : 'Play',
                                        onPressed: player.togglePlaying,
                                        style: IconButton.styleFrom(
                                          backgroundColor: _ink,
                                          foregroundColor: _white,
                                          fixedSize: Size.square(
                                            compact ? 62 : 74,
                                          ),
                                          padding: EdgeInsets.zero,
                                        ),
                                        iconSize: compact ? 38 : 46,
                                        icon: Icon(
                                          player.playing
                                              ? Icons.pause
                                              : Icons.play_arrow_rounded,
                                        ),
                                      ),
                                      _Control(
                                        'Next',
                                        Icons.skip_next_rounded,
                                        player.next,
                                        size: 34,
                                      ),
                                      _Control(
                                        'Shuffle',
                                        Icons.shuffle_rounded,
                                        player.toggleShuffle,
                                        active: player.shuffle,
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(flex: 7),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _Control(
                                        'Copy song details',
                                        Icons.share_outlined,
                                        () async {
                                          await Clipboard.setData(
                                            ClipboardData(
                                              text: '$title — $artist',
                                            ),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Song details copied',
                                                    ),
                                                  ),
                                                );
                                          }
                                        },
                                      ),
                                      _LyricsButton(
                                        player,
                                        title,
                                        key: ValueKey(player.index),
                                      ),
                                      _Control(
                                        'Queue',
                                        Icons.queue_music_rounded,
                                        () => showQueue(context),
                                        size: 29,
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(flex: 2),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _CoverHero extends StatelessWidget {
  const _CoverHero({required this.player, required this.child, this.shuttle});

  final _Player player;
  final Widget child;
  final HeroFlightShuttleBuilder? shuttle;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return Hero(
      tag: player,
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      flightShuttleBuilder: shuttle,
      child: child,
    );
  }
}

class _SpinningCover extends StatefulWidget {
  const _SpinningCover(this.player, this.diameter);
  final _Player player;
  final double diameter;

  @override
  State<_SpinningCover> createState() => _SpinningCoverState();
}

class _SpinningCoverState extends State<_SpinningCover>
    with SingleTickerProviderStateMixin {
  late final turns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 36),
  );
  bool reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reducedMotion = MediaQuery.disableAnimationsOf(context);
    syncRotation();
  }

  @override
  void didUpdateWidget(_SpinningCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncRotation();
  }

  void syncRotation() {
    final rotate = widget.player.playing && !reducedMotion;
    if (rotate == turns.isAnimating) return;
    if (rotate) {
      turns.repeat();
    } else {
      turns.stop();
    }
  }

  @override
  void dispose() {
    turns.dispose();
    super.dispose();
  }

  Widget _shuttle(
    BuildContext context,
    Animation<double> progress,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final player = widget.player;
    final diameter = widget.diameter;
    // On the return flight progress runs from one to zero.
    final rotation = direction == HeroFlightDirection.push
        ? turns.view
        : progress.drive(
            Tween<double>(begin: 0, end: turns.value - turns.value.round()),
          );
    return FittedBox(
      child: ListenableBuilder(
        listenable: player,
        builder: (_, _) => _Disc(player.track.$1, diameter, rotation),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _CoverHero(
    player: widget.player,
    shuttle: _shuttle,
    child: _Disc(widget.player.track.$1, widget.diameter, turns.view),
  );
}

// Keep the old cover visible while the next image is being decoded.
class _PlayerArtwork extends StatefulWidget {
  const _PlayerArtwork(this.art);
  final String art;

  @override
  State<_PlayerArtwork> createState() => _PlayerArtworkState();
}

class _PlayerArtworkState extends State<_PlayerArtwork> {
  late String _visible = widget.art;
  String? _previous;

  ImageProvider _image(String art) =>
      art.startsWith('https://') || art.startsWith('http://')
      ? CachedNetworkImageProvider(art, cacheManager: coverCache)
      : AssetImage('assets/images/home/$art.jpg');

  @override
  void didUpdateWidget(_PlayerArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.art != oldWidget.art) unawaited(_prepare(widget.art));
  }

  Future<void> _prepare(String art) async {
    if (_visible == art) return;
    var failed = false;
    await precacheImage(_image(art), context, onError: (_, _) => failed = true);
    if (!mounted || widget.art != art) return;
    setState(() {
      _previous = _visible;
      _visible = failed ? 'vinyl' : art;
    });
  }

  Widget _picture(String art) => Image(
    image: _image(art),
    // Keep the disc opaque while the cover loads in the overlay.
    frameBuilder: (_, child, frame, _) =>
        frame == null && art != 'vinyl' ? _cover('vinyl') : child,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => _cover('vinyl'),
  );

  @override
  Widget build(BuildContext context) {
    final previous = _previous;
    if (previous == null || MediaQuery.disableAnimationsOf(context)) {
      return _picture(_visible);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        _picture(previous),
        TweenAnimationBuilder<double>(
          key: ValueKey(_visible),
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeInOut,
          onEnd: () => setState(() => _previous = null),
          builder: (_, t, child) => Opacity(opacity: t, child: child),
          child: _picture(_visible),
        ),
      ],
    );
  }
}

class _SongDetails extends StatelessWidget {
  const _SongDetails(this.index, {required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120),
    child: SizedBox(key: ValueKey(index), width: double.infinity, child: child),
  );
}

class _Disc extends StatelessWidget {
  const _Disc(this.art, this.size, this.turns);
  final Animation<double> turns;
  final String art;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Color(0x660f0621),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: ClipOval(
      child: RotationTransition(
        key: const ValueKey('cover-rotation'),
        turns: turns,
        child: RepaintBoundary(child: _PlayerArtwork(art)),
      ),
    ),
  );
}

class _Timeline extends StatefulWidget {
  const _Timeline(this.player, {this.mini = false, required this.generation});
  final int generation;
  final bool mini;
  final _Player player;
  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline>
    with SingleTickerProviderStateMixin {
  double? _drag;
  double _shownFraction = 0;
  double _fromFraction = 0;
  late final _reset = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );

  @override
  void didUpdateWidget(_Timeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.generation != widget.generation) {
      _drag = null;
      _fromFraction = _shownFraction;
      _reset.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _reset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final canSeek = player.api == null || player.loaded;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: Listenable.merge([player.progress, _reset]),
      builder: (context, _) {
        final position = player.progress.value;
        final t = reduced ? 1.0 : Curves.easeOutCubic.transform(_reset.value);
        final value =
            _drag ?? (_fromFraction * player.duration * (1 - t) + position * t);
        _shownFraction = value / player.duration;
        final mini = widget.mini;
        final dragging = _drag != null;
        final bar = SizedBox(
          // Constrain the slider itself so the space above and below the
          // visible track accepts touches too.
          height: mini ? 48 : 56,
          // Block premature seeks without triggering Slider's disabled styling.
          child: IgnorePointer(
            ignoring: !canSeek,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: mini ? 4 : 5,
                trackShape: const RectangularSliderTrackShape(),
                thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: dragging ? 11 : (mini ? 6 : 8),
                  elevation: 0,
                  pressedElevation: 0,
                ),
                overlayColor: Colors.transparent,
              ),
              child: Slider(
                padding: EdgeInsets.zero,
                allowedInteraction: SliderInteraction.tapAndSlide,
                activeColor: _white,
                inactiveColor: _white,
                thumbColor: _white,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                value: value,
                max: player.duration.toDouble(),
                onChanged: (v) {
                  if (!canSeek) return;
                  _reset.value = 1;
                  setState(() => _drag = v);
                },
                onChangeEnd: (v) {
                  setState(() => _drag = null);
                  if (canSeek) player.seek(v);
                },
                semanticFormatterCallback: (v) => _time(v.round()),
              ),
            ),
          ),
        );
        Widget time(int seconds) => Text(
          _time(seconds),
          style: const TextStyle(fontSize: 12, color: _white, height: 1.3),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: mini
              ? Row(
                  spacing: 16,
                  children: [
                    time((_drag ?? position).floor()),
                    Expanded(child: bar),
                    time(player.duration),
                  ],
                )
              : Column(
                  children: [
                    bar,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        time((_drag ?? position).floor()),
                        time(player.duration),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Control extends StatelessWidget {
  const _Control(
    this.label,
    this.icon,
    this.action, {
    this.active = false,
    this.size = 26,
  });
  final String label;
  final IconData icon;
  final VoidCallback action;
  final bool active;
  final double size;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: action,
    iconSize: size,
    padding: EdgeInsets.zero,
    color: active ? _ink : _white,
    icon: Icon(icon),
  );
}

class _LyricsButton extends StatefulWidget {
  const _LyricsButton(this.player, this.title, {super.key});
  final _Player player;
  final String title;

  @override
  State<_LyricsButton> createState() => _LyricsButtonState();
}

class _LyricsButtonState extends State<_LyricsButton> {
  late final _lyrics = widget.player.api?.lyrics(
    widget.player.tracks[widget.player.index].id,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: _lyrics,
    builder: (context, snapshot) {
      final lyrics = snapshot.data;
      return TextButton(
        onPressed: lyrics == null
            ? null
            : () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontWeight: _bold,
                            fontSize: 20,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(lyrics),
                      ],
                    ),
                  ),
                ),
              ),
        style: TextButton.styleFrom(
          foregroundColor: _white,
          disabledForegroundColor: Colors.white38,
          padding: EdgeInsets.zero,
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.keyboard_arrow_up_rounded, size: 22),
            Text(
              'Lyrics',
              style: TextStyle(fontSize: 15, fontWeight: _bold, height: 1.2),
            ),
          ],
        ),
      );
    },
  );
}
