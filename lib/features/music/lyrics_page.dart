part of 'home_page.dart';

const _coral = Color(0xffd94b50);
const _words = TextStyle(
  color: _white,
  fontSize: 16,
  height: 1.5,
  fontWeight: FontWeight.w500,
);
const _sectionTitle = TextStyle(fontSize: 20, height: 1.3, fontWeight: _bold);

void _openSongInfo(BuildContext context, _Player player) {
  final theme = Theme.of(context);
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Theme(
        data: theme,
        child: ListenableBuilder(
          listenable: player,
          builder: (_, _) => _SongInfo(player, key: ValueKey(player.index)),
        ),
      ),
    ),
  );
}

class _SongInfo extends StatefulWidget {
  const _SongInfo(this.player, {super.key});
  final _Player player;

  @override
  State<_SongInfo> createState() => _SongInfoState();
}

class _SongInfoState extends State<_SongInfo> {
  _Player get player => widget.player;
  Track? get song => player.api == null ? null : player.tracks[player.index];
  late Future<SongLyrics?> lyrics = _readLyrics();
  bool expanded = false;
  bool bottom = false;

  Future<SongLyrics?> _readLyrics() async => player.api?.lyrics(song!.id);

  void collapse() => setState(() {
    expanded = false;
    bottom = false;
  });

  @override
  Widget build(BuildContext context) {
    final (_, title, artist) = player.track;
    final color = expanded ? _white : _ink;
    return PopScope(
      canPop: !expanded,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && expanded) collapse();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: expanded
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: expanded ? _coral : const Color(0xfff6fbfe),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 6, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: expanded
                                  ? collapse
                                  : () => Navigator.pop(context),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: _bold,
                                      color: color,
                                    ),
                                  ),
                                  Text(
                                    artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: player.playing ? 'Pause' : 'Play',
                            onPressed: player.togglePlaying,
                            color: color,
                            icon: Icon(
                              player.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_outlined,
                              size: 32,
                            ),
                          ),
                          if (!expanded)
                            IconButton(
                              tooltip: player.liked ? 'Unlike' : 'Like',
                              onPressed: player.toggleLike,
                              color: const Color(0xffef424c),
                              icon: Icon(
                                player.liked
                                    ? Icons.favorite
                                    : Icons.favorite_border,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _SongProgress(player, expanded),
                    Expanded(
                      child: FutureBuilder<SongLyrics?>(
                        future: lyrics,
                        builder: (context, snapshot) {
                          final text = snapshot.data;
                          if (expanded && text != null) return _reader(text);
                          return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            children: [
                              _preview(
                                text,
                                snapshot.connectionState ==
                                    ConnectionState.waiting,
                              ),
                              ..._discovery(artist),
                              if (player.error != null) Text(player.error!),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fade(Widget child, {bool finished = false}) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [_white, _white, finished ? _white : const Color(0x18ffffff)],
      stops: const [0, .55, 1],
    ).createShader(rect),
    child: child,
  );

  Widget _preview(SongLyrics? text, bool loading) => Material(
    color: _coral,
    borderRadius: BorderRadius.circular(11),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: text == null ? null : () => setState(() => expanded = true),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(19, 21, 19, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Lyrics',
              style: TextStyle(color: _white, fontWeight: _bold, fontSize: 20),
            ),
            const SizedBox(height: 18),
            if (text != null)
              Semantics(
                button: true,
                label: 'Open full lyrics',
                child: SizedBox(
                  height: 194,
                  child: text.lines.isNotEmpty
                      ? _TimedLyrics(player, text, preview: true)
                      : _fade(
                          Text(
                            text.text,
                            style: _words,
                            maxLines: 9,
                            overflow: TextOverflow.clip,
                          ),
                        ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loading
                          ? 'Loading lyrics…'
                          : 'Lyrics unavailable for this song.',
                      style: _words,
                    ),
                    if (!loading && song != null)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: _white),
                        onPressed: () => setState(() => lyrics = _readLyrics()),
                        child: const Text('Try again'),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _reader(SongLyrics text) => Column(
    children: [
      Expanded(
        child: text.lines.isNotEmpty
            ? _TimedLyrics(player, text)
            : NotificationListener<Notification>(
                onNotification: (event) {
                  final metrics = switch (event) {
                    ScrollUpdateNotification n => n.metrics,
                    ScrollMetricsNotification n => n.metrics,
                    _ => null,
                  };
                  if (metrics == null) return false;
                  final end = metrics.extentAfter < 12;
                  if (bottom != end) setState(() => bottom = end);
                  return false;
                },
                child: _fade(
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 34, 20, 32),
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(text.text, style: _words),
                    ),
                  ),
                  finished: bottom,
                ),
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 10, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Collapse lyrics',
              onPressed: collapse,
              icon: const CircleAvatar(
                radius: 16,
                backgroundColor: Colors.white24,
                child: Icon(Icons.keyboard_arrow_down_rounded, color: _white),
              ),
            ),
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Share song',
                color: _white,
                onPressed: () => _share(context),
                icon: const Icon(Icons.ios_share_rounded),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Future<void> _share(BuildContext context) async {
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

  Widget _panel(List<Widget> items) => Container(
    margin: const EdgeInsets.only(top: 11),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
    decoration: BoxDecoration(
      color: _white,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: const Color(0xffc1e8fb)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: items,
    ),
  );

  List<Widget> _discovery(String artist) {
    final credits = song?.credits ?? [];
    final lead = credits.firstOrNull;
    final name = lead?.name ?? artist;
    final others = [
      for (var i = 0; i < player.queue.length; i++)
        if (i != player.index) i,
    ];
    final matches = others
        .where(
          (i) => lead == null
              ? name.isNotEmpty && player.queue[i].$3 == name
              : player.tracks[i].credits.any((c) => c.id == lead.id),
        )
        .toList();
    final picks = (matches.isEmpty ? others : matches).take(3).toList();
    return [
      if (picks.isNotEmpty)
        _panel([
          Text.rich(
            TextSpan(
              text: 'Explore ',
              style: _sectionTitle.copyWith(fontWeight: FontWeight.w400),
              children: [
                TextSpan(
                  text: matches.isEmpty ? 'more' : name,
                  style: _sectionTitle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final i in picks) ...[
                if (i != picks.first) const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Tooltip(
                        message: 'Play ${player.queue[i].$2}',
                        child: InkWell(
                          onTap: () => player.select(i),
                          child: _cover(player.queue[i].$1),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              for (var i = picks.length; i < 3; i++)
                const Expanded(child: SizedBox()),
            ],
          ),
        ]),
      if (credits.isNotEmpty || artist.isNotEmpty)
        _panel([
          const Text('Credits', style: _sectionTitle),
          if (credits.isEmpty) _credit(artist, 'Main Artist', null),
          for (final c in credits)
            _credit(c.name, c.role, c == lead ? c.id : null),
        ]),
      Center(
        child: TextButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          label: const Text('Back to player'),
        ),
      ),
    ];
  }

  Widget _credit(String name, String role, int? id) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                role,
                style: const TextStyle(fontSize: 12, color: Color(0xff738594)),
              ),
            ],
          ),
        ),
        if (id != null) _ArtistFollow(player.api!, id),
      ],
    ),
  );
}

class _ArtistFollow extends StatefulWidget {
  const _ArtistFollow(this.api, this.id);
  final MusicApi api;
  final int id;
  @override
  State<_ArtistFollow> createState() => _ArtistFollowState();
}

class _ArtistFollowState extends State<_ArtistFollow> {
  bool? following;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    update();
  }

  Future<void> update() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (following == null) {
        following = await widget.api.isFollowing(widget.id);
      } else {
        await widget.api.setFollowing(widget.id, !following!);
        following = !following!;
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update follow status. Try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: busy ? null : update,
    style: OutlinedButton.styleFrom(
      foregroundColor: _ink,
      side: const BorderSide(color: _ink),
      minimumSize: const Size(66, 32),
      padding: const EdgeInsets.symmetric(horizontal: 13),
    ),
    child: Text(
      following == null
          ? (busy ? '…' : 'Retry')
          : following!
          ? 'Following'
          : 'Follow',
    ),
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
        thumbShape: SliderComponentShape.noThumb,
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

  int get current =>
      widget.lyrics.lineAt((widget.player.progress.value * 1000).round());

  void sync() {
    final next = current;
    if (active == next) return;
    setState(() => active = next);
    if (next >= 0) reveal();
  }

  void reveal({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || browsing || !scroll.hasClients) return;
      final target = keys[math.max(0, active)].currentContext
          ?.findRenderObject();
      if (target == null || !target.attached) return;
      scroll.position.ensureVisible(
        target,
        alignment: widget.preview ? .22 : .38,
        duration: animate && !MediaQuery.disableAnimationsOf(context)
            ? const Duration(milliseconds: 260)
            : Duration.zero,
        curve: Curves.easeOutCubic,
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
    return LayoutBuilder(
      builder: (context, box) {
        final view = SingleChildScrollView(
          controller: scroll,
          physics: preview ? const NeverScrollableScrollPhysics() : null,
          padding: EdgeInsets.fromLTRB(
            preview ? 0 : 20,
            preview ? 0 : 30,
            preview ? 0 : 20,
            box.maxHeight * (preview ? .76 : .60),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, cue) in widget.lyrics.lines.indexed)
                Semantics(
                  key: keys[i],
                  selected: active == i,
                  child: Text(
                    cue.text.isEmpty ? '♪' : cue.text,
                    style: _words.copyWith(
                      color: i == active ? _white : const Color(0xaaffffff),
                      fontWeight: i == active ? _bold : FontWeight.w500,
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
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_white, _white, Color(0x22ffffff)],
                stops: [0, .72, 1],
              ).createShader(rect),
              child: preview ? IgnorePointer(child: view) : view,
            ),
          ),
        );
      },
    );
  }
}
