part of 'home_page.dart';

const _lyricsSurface = Color(0xff393244);

// Let the blurred artwork show through each muted tint.
const _exploreSurface = Color(0xb52b393b);
const _nextSurface = Color(0xb52d3444);
const _descriptionSurface = Color(0xb53e303b);
const _words = TextStyle(
  color: _white,
  fontSize: 22,
  height: 1.45,
  fontWeight: FontWeight.w700,
);
const _sectionTitle = TextStyle(fontSize: 20, height: 1.3, fontWeight: _bold);

Future<void> _shareSong(BuildContext context, _Player player) async {
  final (_, title, artist) = player.track;
  final box = context.findRenderObject() as RenderBox;
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: [title, artist].where((s) => s.isNotEmpty).join(' — '),
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to share this song.')),
      );
    }
  }
}

class _SongInfo extends StatefulWidget {
  const _SongInfo(this.player, this.index);
  final _Player player;
  final int index;
  @override
  State<_SongInfo> createState() => _SongInfoState();
}

class _SongInfoState extends State<_SongInfo> {
  _Player get player => widget.player;
  Track? get song => player.api == null ? null : player.tracks[player.index];
  late Future<SongLyrics?> lyrics = _readLyrics();
  bool expanded = false, vinyl = true;
  final scroll = ScrollController();
  final _playerKey = GlobalKey();
  final _cardKey = GlobalKey();
  Rect? _cardBounds;
  Color lyricsTint = _lyricsSurface;

  Future<void> _matchCover(String art) async {
    try {
      final scheme = await ColorScheme.fromImageProvider(
        provider: _playerImage(art),
      );
      if (!mounted || player.track.$1 != art) return;
      // Keep even bright covers dark enough for secondary lyrics.
      setState(() {
        lyricsTint = Color.lerp(scheme.primary, _musicBackground, .62)!;
      });
    } catch (_) {
      // Keep the dark fallback if the artwork is unavailable.
    }
  }

  Future<SongLyrics?> _readLyrics() async {
    final art = player.track.$1;
    final data = await player.api?.lyrics(song!.id);
    if (data == null ||
        (data.text.trim().isEmpty &&
            !data.lines.any((line) => line.text.trim().isNotEmpty))) {
      return null;
    }
    if (mounted && player.track.$1 == art) unawaited(_matchCover(art));
    return data;
  }

  @override
  void didUpdateWidget(_SongInfo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _cardBounds = null;
      lyricsTint = _lyricsSurface;
      lyrics = _readLyrics();
      expanded = false;
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void moveTo(double offset) {
    if (!scroll.hasClients) return;
    final target = offset.clamp(0.0, scroll.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(target);
      return;
    }
    scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _openLyrics() {
    final card = _cardKey.currentContext!.findRenderObject() as RenderBox;
    final stack = _playerKey.currentContext!.findRenderObject() as RenderBox;
    setState(() {
      _cardBounds =
          card.localToGlobal(Offset.zero, ancestor: stack) & card.size;
      expanded = true;
    });
  }

  void collapse() => setState(() {
    expanded = false;
  });

  Widget compactBar() {
    final (_, title, artist) = player.track;
    return Material(
      key: const ValueKey('compact-player'),
      color: const Color(0xff201d28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 62,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back to top',
                  onPressed: () => moveTo(0),
                  icon: Icon(Icons.keyboard_arrow_up_rounded),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => moveTo(0),
                    child: _Labels(title, artist),
                  ),
                ),
                _LikeButton(player),
                _Control(
                  player.playing ? 'Pause' : 'Play',
                  player.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  player.togglePlaying,
                  size: 32,
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
          ValueListenableBuilder(
            valueListenable: player.progress,
            builder: (_, pos, _) => LinearProgressIndicator(
              value: (pos / player.duration).clamp(0.0, 1.0),
              minHeight: 2,
              color: _white,
              backgroundColor: Colors.white24,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (art, _, artist) = player.track;
    return PopScope(
      canPop: !expanded,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && expanded) collapse();
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, box) {
            final padding = MediaQuery.paddingOf(context);
            final height = math.max(480.0, box.maxHeight - padding.vertical);
            return FutureBuilder<SongLyrics?>(
              future: lyrics,
              builder: (context, snapshot) {
                final text = snapshot.connectionState == ConnectionState.done
                    ? snapshot.data
                    : null;
                return Stack(
                  key: _playerKey,
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: height + padding.top,
                      child: _PlayerBackdrop(art),
                    ),
                    SafeArea(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: ExcludeSemantics(
                            excluding: expanded,
                            child: Stack(
                              children: [
                                SingleChildScrollView(
                                  controller: scroll,
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: height,
                                        child: _PlayerFront(
                                          player,
                                          text,
                                          vinyl,
                                          () => setState(() => vinyl = !vinyl),
                                          () => moveTo(height - 64),
                                        ),
                                      ),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minHeight: height - 64,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            8,
                                            16,
                                            16,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              if (text != null) _preview(text),
                                              ..._discovery(artist),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AnimatedBuilder(
                                  animation: scroll,
                                  builder: (_, child) {
                                    final y = scroll.hasClients
                                        ? scroll.offset
                                        : 0.0;
                                    final reveal = ((y - height + 216) / 64)
                                        .clamp(0.0, 1.0);
                                    if (reveal == 0) {
                                      return const SizedBox.shrink();
                                    }
                                    return ClipRect(
                                      child: FractionalTranslation(
                                        translation: Offset(0, reveal - 1),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: compactBar(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (text != null && _cardBounds != null)
                      _readerTransition(text, box.biggest),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _readerTransition(SongLyrics text, Size size) {
    final bounds = _cardBounds!;
    final screen = Offset.zero & size;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: expanded ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: expanded ? 350 : 290),
      curve: Curves.easeInOutCubic,
      builder: (context, t, child) {
        if (t == 0) return const SizedBox.shrink();
        final rect = Rect.lerp(bounds, screen, t)!;
        // Keep the reader laid out at full size so lyrics never rewrap mid-flight.
        return AbsorbPointer(
          absorbing: t < 1,
          child: ClipRRect(
            clipper: _LyricsClipper(rect, 16 * (1 - t)),
            child: Opacity(
              opacity: t,
              child: ColoredBox(
                color: lyricsTint,
                child: Transform.translate(
                  offset: rect.center - screen.center,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      child: SafeArea(
        child: Column(
          children: [
            _readerHeader(),
            Expanded(child: _reader(text)),
          ],
        ),
      ),
    );
  }

  Widget _readerHeader() {
    final (_, title, artist) = player.track;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Collapse lyrics',
            onPressed: collapse,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: _white),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _white, fontSize: 12),
                ),
              ],
            ),
          ),
          _LikeButton(player),
        ],
      ),
    );
  }

  Widget _preview(SongLyrics text) => Material(
    key: _cardKey,
    color: lyricsTint,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _openLyrics,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Lyrics',
                    style: TextStyle(
                      color: _white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Share song',
                  onPressed: () => _shareSong(context, player),
                  icon: const CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.black26,
                    child: Icon(Icons.share_outlined, color: _white, size: 17),
                  ),
                ),
                IconButton(
                  tooltip: 'Open full lyrics',
                  onPressed: _openLyrics,
                  icon: const CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.black26,
                    child: Icon(
                      Icons.open_in_full_rounded,
                      color: _white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 268, child: _lyricArea(text, preview: true)),
          ],
        ),
      ),
    ),
  );

  Widget _lyricArea(SongLyrics text, {bool preview = false}) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) {
      final edge = math.min(.12, 30 / rect.height);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.transparent, _white, _white, Colors.transparent],
        stops: [0, edge, 1 - edge, 1],
      ).createShader(rect);
    },
    child: text.lines.isNotEmpty
        ? _TimedLyrics(player, text, preview: preview)
        : SingleChildScrollView(
            physics: preview ? const NeverScrollableScrollPhysics() : null,
            padding: EdgeInsets.symmetric(
              horizontal: preview ? 0 : 16,
              vertical: 32,
            ),
            child: Text(text.text, style: _words),
          ),
  );

  Widget _reader(SongLyrics text) => Column(
    children: [
      Expanded(child: _lyricArea(text)),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
        child: Column(
          children: [
            _SongProgress(player, true),
            ValueListenableBuilder(
              valueListenable: player.progress,
              builder: (_, position, _) => DefaultTextStyle(
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_time(position.floor())),
                    Text(_time(player.duration)),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 48),
                const Spacer(),
                IconButton.filled(
                  tooltip: player.playing ? 'Pause' : 'Play',
                  onPressed: player.togglePlaying,
                  style: IconButton.styleFrom(
                    backgroundColor: _white,
                    foregroundColor: _musicBackground,
                    fixedSize: const Size.square(64),
                    padding: EdgeInsets.zero,
                  ),
                  iconSize: 40,
                  icon: Icon(
                    player.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Share song',
                  color: _white,
                  onPressed: () => _shareSong(context, player),
                  icon: const Icon(Icons.share_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
    ],
  );

  Widget _panel(List<Widget> items, {required Color color}) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: items,
        ),
      ),
    ),
  );

  List<Widget> _discovery(String artist) {
    final credits = song?.credits ?? [];
    final lead =
        credits.where((credit) => credit.role == 'Main Artist').firstOrNull ??
        credits.firstOrNull;
    final name = artist.isNotEmpty ? artist : lead?.name ?? '';
    final seen = {(player.track.$2, player.track.$3)};
    final others = [
      for (final (i, entry) in player.queue.indexed)
        if (seen.add((entry.$2, entry.$3))) i,
    ];
    final matches = others
        .where(
          (i) =>
              name.isNotEmpty &&
              player.queue[i].$3.toLowerCase() == name.toLowerCase(),
        )
        .toList();
    final next = player.repeat ? player.index : player._upNext;
    final picks = <int>{...matches, ...others}.take(3).toList();
    return [
      if (picks.isNotEmpty)
        _panel([
          Text.rich(
            TextSpan(
              text: 'Explore ',
              style: _sectionTitle.copyWith(fontWeight: FontWeight.w400),
              children: [
                TextSpan(
                  text: matches.length < picks.length ? 'more' : name,
                  style: _sectionTitle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final i in picks) ...[
                if (i != picks.first) const SizedBox(width: 8),
                Expanded(
                  child: Tooltip(
                    message: 'Play ${player.queue[i].$2}',
                    child: InkWell(
                      onTap: () {
                        player.leaveAlbum();
                        player.select(i);
                        moveTo(0);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: _cover(player.queue[i].$1),
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            player.queue[i].$2,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: _bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              for (var i = picks.length; i < 3; i++)
                const Expanded(child: SizedBox()),
            ],
          ),
        ], color: _exploreSurface),
      if (player.orderLength > 1)
        _panel([
          Row(
            children: [
              const Expanded(child: Text('Up next', style: _sectionTitle)),
              TextButton(
                onPressed: () => _showQueue(context, player),
                child: const Text('Open queue'),
              ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _Art(player.queue[next].$1, 48),
            title: Text(
              player.queue[next].$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              player.queue[next].$3,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.play_arrow_rounded, color: _white),
            onTap: () {
              if (player.repeat) {
                player.seek(0);
              } else {
                player.next();
              }
              moveTo(0);
            },
          ),
        ], color: _nextSurface),
      if (lead != null) _ArtistSection(player, lead, key: ValueKey(lead.id)),
      if (song?.description.trim().isNotEmpty == true)
        _panel([
          _SongDescription(song!.description.trim(), key: ValueKey(song!.id)),
        ], color: _descriptionSurface),
      Center(
        child: TextButton.icon(
          onPressed: () => moveTo(0),
          icon: const Icon(Icons.keyboard_arrow_up_rounded),
          label: const Text('Back to player'),
        ),
      ),
    ];
  }
}

class _LyricsClipper extends CustomClipper<RRect> {
  const _LyricsClipper(this.rect, this.radius);
  final Rect rect;
  final double radius;

  @override
  RRect getClip(Size size) =>
      RRect.fromRectAndRadius(rect, Radius.circular(radius));

  @override
  bool shouldReclip(_LyricsClipper oldClipper) =>
      rect != oldClipper.rect || radius != oldClipper.radius;
}

class _SongDescription extends StatefulWidget {
  const _SongDescription(this.text, {super.key});
  final String text;
  @override
  State<_SongDescription> createState() => _SongDescriptionState();
}

class _SongDescriptionState extends State<_SongDescription> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('About this song', style: _sectionTitle),
      const SizedBox(height: 4),
      LayoutBuilder(
        builder: (context, box) {
          const style = TextStyle(
            fontSize: 14,
            height: 1.5,
            color: Colors.white70,
          );
          final measure = TextPainter(
            text: TextSpan(
              text: widget.text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 4,
          )..layout(maxWidth: box.maxWidth);
          final long = measure.didExceedMaxLines;
          measure.dispose();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.text,
                style: style,
                maxLines: expanded ? null : 4,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
              ),
              if (long)
                TextButton(
                  onPressed: () => setState(() => expanded = !expanded),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: Text(expanded ? 'Show less' : 'See more'),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _SongProgress extends StatelessWidget {
  const _SongProgress(this.player, this.expanded);
  final _Player player;
  final bool expanded;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: player.progress,
    builder: (_, position, _) => SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 2.5,
        activeTrackColor: expanded ? _white : const Color(0xff325775),
        inactiveTrackColor: expanded ? Colors.white38 : const Color(0xffb1c4d1),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
        overlayShape: SliderComponentShape.noOverlay,
        trackShape: const RoundedRectSliderTrackShape(),
      ),
      child: SizedBox(
        height: 28,
        child: Slider(
          padding: EdgeInsets.zero,
          value: position.clamp(0.0, player.duration.toDouble()),
          max: player.duration.toDouble(),
          semanticFormatterCallback: (v) => _time(v.round()),
          onChanged: player.seek,
        ),
      ),
    ),
  );
}

// Follow the audio position, not a timer. Pauses, buffering and seeks use
// the same clock as the player's progress bar.
class _TimedLyrics extends StatefulWidget {
  const _TimedLyrics(this.player, this.lyrics, {this.preview = false});
  final _Player player;
  final SongLyrics lyrics;
  final bool preview;

  @override
  State<_TimedLyrics> createState() => _TimedLyricsState();
}

class _TimedLyricsState extends State<_TimedLyrics> {
  static const _transition = Duration(milliseconds: 340);
  static const _curve = Curves.easeInOut;

  final scroll = ScrollController(keepScrollOffset: false);
  late final keys = List.generate(
    widget.lyrics.lines.length,
    (_) => GlobalKey(),
  );
  int active = -1;
  Timer? resume;
  bool browsing = false;

  @override
  void initState() {
    super.initState();
    active = current;
    widget.player.progress.addListener(sync);
    reveal(animate: false);
  }

  int get current => widget.lyrics.displayLineAt(widget.player.progress.value);

  void sync() {
    final next = current;
    if (active == next) return;
    setState(() => active = next);
    if (next >= 0) reveal();
  }

  void seekToLine(int startMs) {
    resume?.cancel();
    browsing = false;
    final previous = active;
    unawaited(widget.player.seek(startMs / 1000, fromLyrics: true));
    // A tap on the current line won't trigger a new highlight in sync().
    if (active == previous) {
      reveal();
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  void reveal({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || browsing || !scroll.hasClients) return;
      final target = keys[math.max(0, active)].currentContext
          ?.findRenderObject();
      if (target == null || !target.attached) return;
      scroll.position.ensureVisible(
        target,
        alignment: .48,
        duration: animate && !MediaQuery.disableAnimationsOf(context)
            ? _transition
            : Duration.zero,
        curve: _curve,
      );
    });
  }

  bool onScroll(ScrollNotification event) {
    if (event is ScrollStartNotification && event.dragDetails != null) {
      resume?.cancel();
      browsing = true;
    } else if (event is ScrollEndNotification && browsing) {
      resume?.cancel();
      resume = Timer(const Duration(seconds: 4), () {
        browsing = false;
        reveal();
        WidgetsBinding.instance.scheduleFrame();
      });
    }
    return false;
  }

  @override
  void dispose() {
    resume?.cancel();
    widget.player.progress.removeListener(sync);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.preview;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _transition;
    return LayoutBuilder(
      builder: (context, box) {
        final view = SingleChildScrollView(
          controller: scroll,
          physics: preview ? const NeverScrollableScrollPhysics() : null,
          padding: EdgeInsets.fromLTRB(
            preview ? 0 : 16,
            24,
            preview ? 0 : 16,
            box.maxHeight * .52,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, cue) in widget.lyrics.lines.indexed)
                Semantics(
                  key: keys[i],
                  selected: active == i,
                  button: !preview,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: preview ? null : () => seekToLine(cue.startMs),
                    child: Padding(
                      // Keep line positions stable while the highlight moves.
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: AnimatedScale(
                        alignment: Alignment.centerLeft,
                        scale: i == active ? 1 : .78,
                        duration: duration,
                        curve: _curve,
                        child: AnimatedDefaultTextStyle(
                          duration: duration,
                          curve: _curve,
                          style: _words.copyWith(
                            fontSize: preview ? 26 : 28,
                            height: 1.3,
                            color: i == active
                                ? _white
                                : const Color(0xb8ffffff),
                          ),
                          child: Text(cue.text.isEmpty ? '♪' : cue.text),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        return NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            reveal(animate: false);
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: onScroll,
            child: preview ? IgnorePointer(child: view) : view,
          ),
        );
      },
    );
  }
}
