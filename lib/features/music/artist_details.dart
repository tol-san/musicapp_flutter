part of 'home_page.dart';

class _ArtistSection extends StatefulWidget {
  const _ArtistSection(this.player, this.lead, {required super.key});
  final _Player player;
  final ArtistCredit lead;
  @override
  State<_ArtistSection> createState() => _ArtistSectionState();
}

class _ArtistSectionState extends State<_ArtistSection> {
  late final profile = widget.player.api!.artistProfile(widget.lead.id);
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
        following = await widget.player.api!.isFollowing(widget.lead.id);
      } else {
        await widget.player.api!.setFollowing(widget.lead.id, !following!);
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

  Widget followButton() => OutlinedButton(
    onPressed: busy ? null : update,
    style: OutlinedButton.styleFrom(
      foregroundColor: _white,
      side: const BorderSide(color: Colors.white54),
      minimumSize: const Size(66, 32),
      padding: const EdgeInsets.symmetric(horizontal: 13),
    ),
    child: Text(
      following == null
          ? (busy ? 'Follow' : 'Retry')
          : following!
          ? 'Following'
          : 'Follow',
    ),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<ArtistProfile?>(
    future: profile,
    builder: (context, snapshot) {
      final info = snapshot.data ?? const ArtistProfile();
      final lead = widget.lead;
      final player = widget.player;
      final photo = _artistImageUrl(info, lead);
      final count = info.monthlyListeners;
      final bio = _ArtistBio(info.bio, compact: true);
      final hasProfile =
          photo != null ||
          !bio.isEmpty ||
          count != null ||
          info.trackCount != null;
      void openProfile() => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Theme(
            data: _musicTheme,
            child: FutureBuilder<ArtistProfile?>(
              future: profile,
              initialData: info,
              builder: (_, result) {
                final details = result.data ?? info;
                return _ArtistDetails(
                  player,
                  lead,
                  details,
                  _artistImageUrl(details, lead),
                  initialFollowing: following,
                  onFollow: (value) {
                    if (mounted) setState(() => following = value);
                  },
                  fromPlayer: true,
                );
              },
            ),
          ),
        ),
      );
      if (!hasProfile) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Material(
          color: const Color(0xeb25252b),
          borderRadius: BorderRadius.circular(15),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: openProfile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ArtistImage(photo, lead.name, header: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lead.name,
                                  style: _sectionTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (count != null)
                                  Text(
                                    '${_shortCount(count)} monthly ${count == 1 ? "listener" : "listeners"}',
                                    style: const TextStyle(
                                      color: _musicMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          followButton(),
                        ],
                      ),
                      if (!bio.isEmpty) ...[const SizedBox(height: 10), bio],
                      const SizedBox(height: 8),
                      Text(
                        bio.isEmpty ? 'View artist' : 'See more',
                        style: const TextStyle(
                          color: _musicAccent,
                          fontWeight: _bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

String? _artistImageUrl(ArtistProfile info, ArtistCredit credit) {
  for (final url in [info.imageUrl, credit.imageUrl]) {
    final uri = Uri.tryParse(url ?? '');
    if (uri != null &&
        uri.host.isNotEmpty &&
        (uri.scheme == 'https' || uri.scheme == 'http')) {
      return url;
    }
  }
  return null;
}

String _shortCount(int count) {
  for (final (factor, suffix) in const [
    (1000000000, 'B'),
    (1000000, 'M'),
    (1000, 'K'),
  ]) {
    if (count >= factor) {
      return '${(count / factor).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}$suffix';
    }
  }
  return count.toString();
}

String _listenerCount(int count) => count.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

class _ArtistImage extends StatelessWidget {
  const _ArtistImage(this.url, this.name, {this.header = false});
  final String? url;
  final String name;
  final bool header;
  @override
  Widget build(BuildContext context) {
    final label = Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 0),
      child: Text(
        'About the artist',
        style: const TextStyle(fontSize: 16, fontWeight: _bold, color: _white),
      ),
    );
    final fallback = header ? label : const SizedBox.shrink();
    if (url == null) return fallback;
    return CachedNetworkImage(
      imageUrl: url!,
      cacheManager: coverCache,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
      imageBuilder: (_, image) => AspectRatio(
        aspectRatio: header ? 1.5 : 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image(
              image: image,
              alignment: const Alignment(0, -.35),
              fit: BoxFit.cover,
              semanticLabel: name,
            ),
            if (header) ...[
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.center,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
              ),
              Align(alignment: Alignment.topLeft, child: label),
            ],
          ],
        ),
      ),
    );
  }
}

enum _ArtistAction { share, follow, radio }

class _ArtistDetails extends StatefulWidget {
  const _ArtistDetails(
    this.player,
    this.lead,
    this.info,
    this.photo, {
    this.initialFollowing,
    this.onFollow,
    this.fromPlayer = false,
  });
  final _Player player;
  final ArtistCredit lead;
  final ArtistProfile info;
  final String? photo;
  final bool? initialFollowing;
  final ValueChanged<bool>? onFollow;
  final bool fromPlayer;
  @override
  State<_ArtistDetails> createState() => _ArtistDetailsState();
}

class _ArtistDetailsState extends State<_ArtistDetails> {
  _Player get player => widget.player;
  ArtistCredit get lead => widget.lead;
  MusicApi get api => player.api!;
  late bool? following = widget.initialFollowing;
  bool saving = false, expanded = false, likedOnly = false;
  bool failed = false;
  late List<Track> songs = player.tracks
      .where((song) => song.credits.any((credit) => credit.id == lead.id))
      .toList();

  @override
  void initState() {
    super.initState();
    loadSongs();
    if (following == null) changeFollow();
  }

  Future<void> loadSongs() async {
    try {
      final ranked = await api.artistTopTracks(lead.id);
      if (mounted) {
        setState(() {
          songs = ranked;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> changeFollow() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final old = following;
      if (old == null) {
        following = await api.isFollowing(lead.id);
      } else {
        await api.setFollowing(lead.id, !old);
        following = !old;
        widget.onFollow?.call(!old);
      }
    } catch (_) {
      if (mounted && following != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update follow status.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  bool openingRadio = false;

  Future<void> artistOptions() async {
    final action = await _songSheet<_ArtistAction>(
      context,
      (ctx) => [
        ListTile(
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: _musicSurface,
            child: ClipOval(
              child: SizedBox.square(
                dimension: 48,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const Icon(Icons.person_rounded, color: _musicMuted),
                    _ArtistImage(widget.photo, lead.name),
                  ],
                ),
              ),
            ),
          ),
          title: Text(lead.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        const Divider(height: 16, color: Colors.white12),
        ListTile(
          leading: const Icon(Icons.share_outlined),
          title: const Text('Share'),
          onTap: () => Navigator.pop(ctx, _ArtistAction.share),
        ),
        ListTile(
          leading: Icon(
            following == true
                ? Icons.close_rounded
                : Icons.person_add_alt_rounded,
          ),
          title: Text(
            following == true
                ? 'Stop Following'
                : following == null && !saving
                ? 'Retry follow status'
                : 'Follow',
          ),
          enabled: !saving,
          onTap: saving ? null : () => Navigator.pop(ctx, _ArtistAction.follow),
        ),
        if (songs.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.sensors_rounded),
            title: const Text('Go to artist radio'),
            enabled: !player.busy && !openingRadio,
            onTap: player.busy || openingRadio
                ? null
                : () => Navigator.pop(ctx, _ArtistAction.radio),
          ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _ArtistAction.share:
        await share(lead.name);
      case _ArtistAction.follow:
        await changeFollow();
      case _ArtistAction.radio:
        await openArtistRadio();
    }
  }

  Future<void> openArtistRadio() async {
    if (openingRadio || player.busy || songs.isEmpty) return;
    openingRadio = true;
    final seed = songs.first;
    try {
      final related = await api.similarTracks(seed.id);
      if (!mounted ||
          ModalRoute.of(context)?.isCurrent != true ||
          player.busy) {
        return;
      }
      final seen = {seed.id};
      final mix = [
        seed,
        for (final song in [...related, ...songs])
          if (seen.add(song.id)) song,
      ];
      if (mix.length == 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No similar songs available.')),
        );
        return;
      }
      player.playAlbum(0, mix, 0, title: '${lead.name} Radio');
      _showQueue(context, player);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiError(error))));
      }
    } finally {
      openingRadio = false;
    }
  }

  Future<void> share(String text) async {
    final box = context.findRenderObject() as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to share right now.')),
        );
      }
    }
  }

  Widget header(BuildContext context) {
    final url = widget.photo;
    final username = widget.info.username;
    return LayoutBuilder(
      builder: (_, constraints) => SizedBox(
        height: (constraints.maxWidth * .76).clamp(260.0, 440.0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff765599), Color(0xff272038)],
                ),
              ),
              child: Icon(
                Icons.person_rounded,
                size: 160,
                color: Colors.white24,
              ),
            ),
            if (url != null)
              CachedNetworkImage(
                imageUrl: url,
                cacheManager: coverCache,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -.32),
                fadeInDuration: Duration.zero,
                errorWidget: (_, _, _) => const SizedBox.shrink(),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .32, .53, 1],
                  colors: [
                    Colors.black45,
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xf5101014),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lead.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -1.2,
                      color: _white,
                    ),
                  ),
                  if (username != null && username.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      '@$username',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: _bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget catalog(BuildContext context) => ListenableBuilder(
    listenable: player,
    builder: (context, _) {
      final known = {
        for (final (i, t) in player.tracks.indexed)
          t.id: player.favorites.contains(i),
      };
      bool liked(Track t) => known[t.id] ?? t.liked;
      final favorites = songs.where(liked).toList();
      final filter = likedOnly && favorites.isNotEmpty;
      final list = filter ? favorites : songs;
      final title = filter ? 'Liked songs · ${lead.name}' : lead.name;
      final active = player.albumId == 0 && player.collectionTitle == title;
      final playing = active && player.playing;
      final disabled = list.isEmpty || player.busy;
      void play(int index) {
        if (player.tracks.isNotEmpty &&
            player.tracks[player.index].id == list[index].id &&
            (active || player.playing)) {
          player.togglePlaying();
        } else {
          player.playAlbum(0, list, index, title: title);
        }
      }

      final count = widget.info.monthlyListeners;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (count != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 2),
              child: Row(
                children: [
                  Text(
                    _listenerCount(count),
                    style: const TextStyle(color: _musicMuted, fontSize: 15),
                  ),
                  Flexible(
                    child: Text(
                      count == 1 ? ' monthly listener' : ' monthly listeners',
                      style: const TextStyle(color: _musicMuted, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: saving ? null : changeFollow,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  child: Text(
                    following == true
                        ? 'Following'
                        : following == null && !saving
                        ? 'Retry'
                        : 'Follow',
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Shuffle',
                  onPressed: (!active && disabled) || list.length < 2
                      ? null
                      : () {
                          if (active) {
                            player.toggleShuffle();
                          } else {
                            player.playAlbum(
                              0,
                              list,
                              0,
                              title: title,
                              shuffled: true,
                            );
                          }
                        },
                  icon: Icon(
                    Icons.shuffle_rounded,
                    color: active && player.shuffle ? _musicAccent : null,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: playing ? 'Pause' : 'Play',
                  style: IconButton.styleFrom(
                    backgroundColor: _musicAccent,
                    foregroundColor: _musicBackground,
                    fixedSize: const Size.square(54),
                  ),
                  onPressed: disabled
                      ? null
                      : () {
                          if (active) {
                            player.togglePlaying();
                          } else {
                            player.playAlbum(0, list, 0, title: title);
                          }
                        },
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 32,
                  ),
                ),
              ],
            ),
          ),
          if (favorites.isNotEmpty)
            ListTile(
              contentPadding: _inset,
              leading: Stack(
                clipBehavior: Clip.none,
                children: [
                  _Art(
                    widget.photo ?? _entry(favorites.first).$1,
                    48,
                    round: true,
                  ),
                  const Positioned(
                    bottom: -2,
                    right: -2,
                    child: CircleAvatar(
                      radius: 11,
                      backgroundColor: _musicBackground,
                      child: Icon(
                        Icons.favorite_rounded,
                        color: _musicAccent,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
              title: const Text(
                'Liked songs',
                style: TextStyle(fontSize: 15, fontWeight: _bold),
              ),
              subtitle: Text(
                '${favorites.length} ${favorites.length == 1 ? "song" : "songs"} · ${lead.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: _musicMuted),
              ),
              trailing: Icon(
                filter
                    ? Icons.expand_less_rounded
                    : Icons.chevron_right_rounded,
              ),
              onTap: () => setState(() {
                likedOnly = !filter;
                expanded = false;
              }),
            ),
          if (list.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      filter
                          ? 'Liked songs'
                          : failed
                          ? 'Songs'
                          : 'Popular',
                      style: _sectionTitle,
                    ),
                  ),
                  if (list.length > 5)
                    TextButton(
                      onPressed: () => setState(() => expanded = !expanded),
                      child: Text(
                        expanded ? 'Show less' : 'Show all',
                        style: const TextStyle(
                          color: _musicMuted,
                          fontWeight: _bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (final (i, song)
                in list.take(expanded ? list.length : 5).indexed)
              songRow(song, i, liked(song), () => play(i)),
          ] else if (failed)
            Center(
              child: TextButton(
                onPressed: loadSongs,
                child: const Text('Retry songs'),
              ),
            ),
        ],
      );
    },
  );

  Widget songRow(Track song, int i, bool liked, VoidCallback play) {
    final (art, name, by) = _entry(song);
    final current =
        player.tracks.isNotEmpty && player.tracks[player.index].id == song.id;
    final live = current && player.playing && !player.busy;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 18, right: 4),
      horizontalTitleGap: 12,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            child: live
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: _PlayingEqualizer(),
                  )
                : Text('${i + 1}', style: const TextStyle(fontSize: 13)),
          ),
          _Art(art, 48),
        ],
      ),
      title: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: current ? _musicAccent : _white,
        ),
      ),
      subtitle: Text(
        song.plays == null ? by : _listenerCount(song.plays!),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _musicMuted, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (liked)
            const Icon(
              Icons.check_circle_rounded,
              color: _musicAccent,
              size: 18,
            ),
          IconButton(
            tooltip: 'More options for $name',
            icon: const Icon(Icons.more_vert_rounded, color: _musicMuted),
            onPressed: () => trackOptions(song, play),
          ),
        ],
      ),
      onTap: player.busy ? null : play,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bio = _ArtistBio(widget.info.bio);
    final button = IconButton.styleFrom(
      backgroundColor: Colors.black45,
      foregroundColor: _white,
    );
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Center(
            child: IconButton(
              style: button,
              tooltip: 'Back',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'Artist options',
              style: button,
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: artistOptions,
            ),
          ),
        ],
      ),
      bottomNavigationBar: _PlayerBar(
        player,
        compact: true,
        onOpenPlayer: widget.fromPlayer ? () => Navigator.pop(context) : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              header(context),
              catalog(context),
              if (!bio.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 24, 18, 0),
                  child: bio,
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayingEqualizer extends StatefulWidget {
  const _PlayingEqualizer();

  @override
  State<_PlayingEqualizer> createState() => _PlayingEqualizerState();
}

class _PlayingEqualizerState extends State<_PlayingEqualizer>
    with SingleTickerProviderStateMixin {
  late final beat = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      beat.stop();
    } else if (!beat.isAnimating) {
      beat.repeat();
    }
  }

  @override
  void dispose() {
    beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Playing',
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size.square(18),
        painter: _EqualizerPainter(beat),
      ),
    ),
  );
}

class _EqualizerPainter extends CustomPainter {
  _EqualizerPainter(this.beat) : super(repaint: beat);
  final Animation<double> beat;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _musicAccent;
    final phase = beat.value * 2 * math.pi;
    const heights = [7.0, 12.0, 9.0, 6.0];
    for (var i = 0; i < heights.length; i++) {
      final height = heights[i] + 2.5 * math.sin(phase * (2 + i % 2) + i * 1.6);
      final bar = Rect.fromLTWH(
        1.0 + i * 4.4,
        size.height - 2 - height,
        3,
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(1)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EqualizerPainter oldDelegate) => beat != oldDelegate.beat;
}

enum _ArtistPlatform {
  youtube('YouTube', FontAwesomeIcons.youtube),
  apple('Apple Music', FontAwesomeIcons.apple),
  facebook('Facebook', FontAwesomeIcons.facebook),
  instagram('Instagram', FontAwesomeIcons.instagram),
  tiktok('TikTok', FontAwesomeIcons.tiktok),
  spotify('Spotify', FontAwesomeIcons.spotify);

  const _ArtistPlatform(this.label, this.icon);
  final String label;
  final FaIconData icon;

  static _ArtistPlatform? forHost(String host) =>
      switch (host.replaceFirst(RegExp(r'^www\.'), '')) {
        'youtube.com' ||
        'm.youtube.com' ||
        'music.youtube.com' ||
        'youtu.be' => youtube,
        'music.apple.com' => apple,
        'facebook.com' ||
        'm.facebook.com' ||
        'web.facebook.com' ||
        'fb.com' ||
        'fb.watch' => facebook,
        'instagram.com' || 'instagr.am' => instagram,
        'tiktok.com' ||
        'm.tiktok.com' ||
        'vm.tiktok.com' ||
        'vt.tiktok.com' => tiktok,
        'open.spotify.com' ||
        'spotify.com' ||
        'spotify.link' ||
        'spotify.app.link' ||
        'spoti.fi' => spotify,
        _ => null,
      };
}

class _ArtistBio extends StatelessWidget {
  final bool compact;
  final links = <Uri, _ArtistPlatform>{};
  late final String text;
  bool get isEmpty => links.isEmpty && text.isEmpty;

  static final _url = RegExp(
    r'\b(?:https?://|www\.|(?:[a-z0-9-]+\.)+[a-z]{2,}/)\S+',
    caseSensitive: false,
  );
  static final _platform = RegExp(
    r'^(youtube|apple music|facebook|instagram|tiktok|spotify|twitter|x|telegram|soundcloud)$',
    caseSensitive: false,
  );
  static final _social = RegExp(
    r'^(?:facebook|instagram|twitter|x|tiktok|telegram|threads|snapchat|'
    r'whatsapp|soundcloud|spotify|linkedin|discord|youtube|apple music|ig|fb)'
    r'\s*(?:[·•:–-]\s*|\s+@)\S*\s*$',
    caseSensitive: false,
  );

  _ArtistBio(String bio, {this.compact = false}) {
    final lines = <String>[];
    for (final line in bio.split('\n')) {
      final remaining = line.replaceAllMapped(_url, (match) {
        final raw = match[0]!.replaceFirst(RegExp(r'[.,;!?)]+$'), '');
        final url = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
        if (url == null || url.userInfo.isNotEmpty) return '';
        final platform = _ArtistPlatform.forHost(url.host);
        if (platform != null) links[url] = platform;
        return '';
      }).trim();
      if ((remaining != line.trim() && _platform.hasMatch(remaining)) ||
          _social.hasMatch(remaining) ||
          RegExp(r'^@[\w.]+$').hasMatch(remaining)) {
        continue;
      }
      if (remaining != line.trim() &&
          (remaining.isEmpty ||
              RegExp(r'^[\w ]{1,30}[·•:–-]$').hasMatch(remaining))) {
        continue;
      }
      lines.add(remaining);
    }
    text = lines.join('\n').trim();
  }

  Future<void> _openLink(BuildContext context, Uri url) async {
    final link = url.replace(scheme: 'https');
    for (final mode in const [
      LaunchMode.externalNonBrowserApplication,
      LaunchMode.externalApplication,
    ]) {
      if (!context.mounted) return;
      try {
        if (await launchUrl(link, mode: mode)) return;
      } catch (error) {
        debugPrint('Artist link failed ($mode, ${error.runtimeType})');
      }
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xff26262e),
          duration: const Duration(seconds: 3),
          persist: false,
          content: const Text(
            'Could not open link',
            style: TextStyle(color: _white),
          ),
          action: SnackBarAction(
            label: 'Copy link',
            textColor: _musicAccent,
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: link.toString())),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (text.isNotEmpty)
          Text(
            text,
            maxLines: compact ? 4 : null,
            overflow: compact ? TextOverflow.ellipsis : TextOverflow.clip,
            style: compact
                ? const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Colors.white70,
                  )
                : const TextStyle(fontSize: 16, height: 1.6),
          ),
        if (text.isNotEmpty && links.isNotEmpty) const SizedBox(height: 12),
        if (links.isNotEmpty)
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final link in links.entries)
                IconButton(
                  tooltip: link.value.label,
                  onPressed: () => _openLink(context, link.key),
                  style: IconButton.styleFrom(fixedSize: const Size.square(48)),
                  icon: FaIcon(link.value.icon, size: 22),
                ),
            ],
          ),
      ],
    );
  }
}
