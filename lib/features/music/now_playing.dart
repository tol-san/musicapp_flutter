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
                  final (art, title, artist) = player.track;
                  return Column(
                    children: [
                      SizedBox(
                        height: header,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Back',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 26,
                                  color: _ink,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: compact ? 25 : 30,
                                        height: 1.25,
                                        fontWeight: _bold,
                                      ),
                                    ),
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
                                _Disc(
                                  art,
                                  diameter,
                                  spinning: player.playing && !player.busy,
                                ),
                                const Spacer(flex: 3),
                                _Timeline(
                                  player,
                                  key: ValueKey(player.generation),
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
                                        icon:
                                            player.showLoading && !player.loaded
                                            ? const _LoadingRing()
                                            : Icon(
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

class _SpinningCover extends StatefulWidget {
  const _SpinningCover(this.art, this.spinning);
  final String art;
  final bool spinning;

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
    final rotate = widget.spinning && !reducedMotion;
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

  @override
  Widget build(BuildContext context) => RotationTransition(
    key: const ValueKey('cover-rotation'),
    turns: turns,
    child: RepaintBoundary(child: _cover(widget.art)),
  );
}

class _Disc extends StatelessWidget {
  const _Disc(this.art, this.size, {required this.spinning});
  final bool spinning;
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
    child: ClipOval(child: _SpinningCover(art, spinning)),
  );
}

class _Timeline extends StatefulWidget {
  const _Timeline(this.player, {super.key});
  final _Player player;
  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final enabled = player.api == null || player.loaded;
    return ValueListenableBuilder<double>(
      valueListenable: player.progress,
      builder: (context, position, _) {
        final value = _drag ?? position;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 19),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  trackShape: const RectangularSliderTrackShape(),
                  thumbShape: RoundSliderThumbShape(
                    enabledThumbRadius: _drag == null ? 4 : 7,
                    elevation: 0,
                    pressedElevation: 0,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 14,
                  ),
                ),
                child: Slider(
                  padding: EdgeInsets.zero,
                  activeColor: _white,
                  inactiveColor: Colors.white54,
                  value: value,
                  max: player.duration.toDouble(),
                  onChanged: enabled ? (v) => setState(() => _drag = v) : null,
                  onChangeEnd: (v) {
                    setState(() => _drag = null);
                    player.seek(v);
                  },
                  semanticFormatterCallback: (v) => _time(v.round()),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final time in [value.floor(), player.duration])
                    Text(
                      _time(time),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _white,
                        height: 1.3,
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LoadingRing extends StatelessWidget {
  const _LoadingRing();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 24,
    child: CircularProgressIndicator(
      semanticsLabel: 'Loading audio',
      color: _white,
      strokeWidth: 2,
    ),
  );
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
