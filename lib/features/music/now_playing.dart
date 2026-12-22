part of 'home_page.dart';

String _time(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class _NowPlaying extends StatelessWidget {
  const _NowPlaying(this.player);
  final _Player player;

  @override
  Widget build(BuildContext context) => Theme(
    data: _musicTheme,
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: ListenableBuilder(
        listenable: player,
        builder: (_, _) => _SongInfo(player, player.index),
      ),
    ),
  );
}

void _showQueue(BuildContext context, _Player player) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Theme(data: _musicTheme, child: _Queue(player)),
    ),
  );
}

class _PlayerBackdrop extends StatelessWidget {
  const _PlayerBackdrop(this.art);
  final String art;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: 75,
              sigmaY: 75,
              tileMode: TileMode.clamp,
            ),
            child: _PlayerArtwork(art),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x95181520),
                  Color(0xbc16151e),
                  _musicBackground,
                ],
                stops: [0, .52, 1],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PlayerFront extends StatelessWidget {
  const _PlayerFront(
    this.player,
    this.lyrics,
    this.vinyl,
    this.toggleCover,
    this.showLyrics,
  );
  final _Player player;
  final SongLyrics? lyrics;
  final bool vinyl;
  final VoidCallback toggleCover, showLyrics;

  @override
  Widget build(BuildContext context) {
    final (art, title, artist) = player.track;
    final album = player.api == null ? null : player.tracks[player.index].album;
    final source = player.albumId != null && player.albumId! < 0
        ? _catalog[-player.albumId! - 1].title
        : album?.title;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 650;
        final narrow = box.maxWidth < 350;
        final inset = narrow ? 14.0 : 22.0;
        return Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  _Control(
                    'Back',
                    Icons.keyboard_arrow_down_rounded,
                    () => Navigator.pop(context),
                    size: 32,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          source == null
                              ? 'Now playing'
                              : player.albumId != null && player.albumId! < 0
                              ? 'Playing from playlist'
                              : 'Playing from album',
                          style: TextStyle(
                            fontSize: source == null ? 14 : 11,
                            fontWeight: source == null
                                ? _bold
                                : FontWeight.normal,
                          ),
                        ),
                        if (source != null)
                          Text(
                            source,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: _bold,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More options',
                    color: _musicSurface,
                    icon: const Icon(Icons.more_vert_rounded, color: _white),
                    onSelected: (choice) async {
                      if (choice == 'cover') {
                        toggleCover();
                        return;
                      }
                      await Clipboard.setData(
                        ClipboardData(text: '$title — $artist'),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Song details copied')),
                        );
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'cover',
                        child: Text(
                          vinyl ? 'Show square artwork' : 'Vinyl mode',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'copy',
                        child: Text('Copy song details'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: inset + 4,
                  vertical: compact ? 5 : 14,
                ),
                child: LayoutBuilder(
                  builder: (_, bounds) {
                    final size = math.min(bounds.maxWidth, bounds.maxHeight);
                    return Center(
                      child: vinyl
                          ? _SpinningCover(player, size)
                          : _CoverHero(
                              player: player,
                              child: Container(
                                key: const ValueKey('album-artwork'),
                                width: size,
                                height: size,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black38,
                                      blurRadius: 22,
                                      offset: Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: _PlayerArtwork(art),
                              ),
                            ),
                    );
                  },
                ),
              ),
            ),
            if (lyrics != null && lyrics!.lines.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 10),
                child: ValueListenableBuilder(
                  valueListenable: player.progress,
                  builder: (_, pos, _) {
                    final line = lyrics!.lineAt((pos * 1000).round());
                    return InkWell(
                      onTap: showLyrics,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          line < 0 ? '♪' : lyrics!.lines[line].text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _white,
                            fontWeight: _bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset,
                compact ? 4 : 12,
                inset - 8,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SongDetails(
                      player.index,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PlayerTitle(title, compact: compact),
                          Text(
                            player.error ?? artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _LikeButton(player),
                ],
              ),
            ),
            _Timeline(player, generation: player.timelineGeneration),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: inset - 8,
                vertical: compact ? 4 : 12,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Control(
                    'Shuffle',
                    Icons.shuffle_rounded,
                    player.toggleShuffle,
                    active: player.shuffle,
                    size: 23,
                  ),
                  _Control(
                    'Previous',
                    Icons.skip_previous_rounded,
                    player.previous,
                    size: 36,
                  ),
                  IconButton.filled(
                    tooltip: player.playing ? 'Pause' : 'Play',
                    onPressed: player.togglePlaying,
                    style: IconButton.styleFrom(
                      backgroundColor: _white,
                      foregroundColor: _musicBackground,
                      fixedSize: Size.square(compact ? 58 : 68),
                      padding: EdgeInsets.zero,
                    ),
                    iconSize: compact ? 38 : 44,
                    icon: Icon(
                      player.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                  _Control(
                    'Next',
                    Icons.skip_next_rounded,
                    player.next,
                    size: 36,
                  ),
                  _Control(
                    'Repeat',
                    Icons.repeat_rounded,
                    player.toggleRepeat,
                    active: player.repeat,
                    size: 23,
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                inset - 8,
                0,
                inset - 8,
                compact ? 4 : 12,
              ),
              child: Row(
                children: [
                  if (lyrics != null)
                    TextButton.icon(
                      onPressed: showLyrics,
                      style: TextButton.styleFrom(foregroundColor: _white),
                      icon: const Icon(Icons.lyrics_outlined, size: 21),
                      label: const Text('Lyrics'),
                    ),
                  const Spacer(),
                  Builder(
                    builder: (ctx) => _Control(
                      'Share song',
                      Icons.share_outlined,
                      () => _shareSong(ctx, player),
                      size: 22,
                    ),
                  ),
                  _Control(
                    'Queue',
                    Icons.queue_music_rounded,
                    () => _showQueue(context, player),
                    size: 27,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LikeButton extends StatelessWidget {
  const _LikeButton(this.player);
  final _Player player;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: player.liked ? 'Unlike' : 'Like',
    onPressed: player.toggleLike,
    icon: Icon(
      player.liked
          ? Icons.favorite_rounded
          : Icons.favorite_border_rounded,
      color: player.liked ? const Color(0xffe8bbce) : Colors.white70,
      size: 30,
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
  const _Timeline(this.player, {required this.generation});
  final int generation;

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

        final dragging = _drag != null;
        final bar = SizedBox(
          // Constrain the slider itself so the space above and below the
          // visible track accepts touches too.
          height: 36,
          // Block premature seeks without triggering Slider's disabled styling.
          child: IgnorePointer(
            ignoring: !canSeek,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                trackShape: const RectangularSliderTrackShape(),
                thumbShape: RoundSliderThumbShape(
                  enabledThumbRadius: dragging ? 11 : 5,
                  elevation: 0,
                  pressedElevation: 0,
                ),
                overlayColor: Colors.transparent,
              ),
              child: Slider(
                padding: EdgeInsets.zero,
                allowedInteraction: SliderInteraction.tapAndSlide,
                activeColor: _white,
                inactiveColor: Colors.white30,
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
          child: Column(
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
    color: active ? _musicAccent : _white,
    icon: Icon(icon),
  );
}
