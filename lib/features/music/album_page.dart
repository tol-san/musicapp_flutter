part of 'home_page.dart';

class _AlbumPage extends StatefulWidget {
  const _AlbumPage(
    this.player,
    this.session, {
    this.album,
    this.item,
    this.personalId,
    this.personalSongs,
  }) : assert((album == null) != (item == null));
  final int? personalId;
  final List<Track>? personalSongs;
  final Release? album;
  final _Result? item;
  final _SearchSession session;
  final _Player player;
  @override
  State<_AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<_AlbumPage> {
  Release get album => widget.album!;
  String get title => widget.item?.title ?? album.title;
  bool get playlist => widget.item?.kind == 'Playlist';
  int get collectionId => widget.personalId != null
      ? -_catalog.length - 1 - widget.personalId!
      : widget.album?.id ?? -1 - _catalog.indexOf(widget.item!);
  bool get saved => widget.item == null
      ? widget.session.savedAlbums.contains(album.id)
      : widget.session.saved.contains(widget.item);
  void toggleSave() => setState(() {
    if (widget.item case final item?) {
      widget.session.toggle(item);
    } else {
      final id = album.id;
      final add = !widget.session.savedAlbums.contains(id);
      widget.session.change(
        () => add
            ? widget.session.savedAlbums.add(id)
            : widget.session.savedAlbums.remove(id),
      );
    }
  });
  _Player get player => widget.player;
  late final ImageProvider cover;
  Color tint = const Color(0xff392741);
  List<Track> songs = [];
  bool loading = true, cached = false;

  @override
  void initState() {
    super.initState();
    if (widget.item case final item?) {
      cover = AssetImage('assets/images/home/${item.art}.jpg');
      songs =
          widget.personalSongs ??
          (playlist
              ? _mixTracks(item, player.tracks)
              : player.tracks
                    .where(
                      (t) =>
                          t.album?.title.toLowerCase() ==
                          item.title.toLowerCase(),
                    )
                    .toList());
      loading = false;
      tint = const [
        Color(0xff48352e),
        Color(0xff23374c),
        Color(0xff40234a),
      ][collectionId.abs() % 3];
      return;
    }
    final preview = player.api!.albumPreviews.value[album.id];
    cover = preview != null
        ? MemoryImage(preview.bytes)
        : album.cover?.isNotEmpty == true
        ? CachedNetworkImageProvider(album.cover!, cacheManager: coverCache)
        : const AssetImage('assets/images/home/vinyl.jpg');
    if (preview != null || album.cover?.isNotEmpty == true) _sample();
    _load();
  }

  Future<void> _sample() async {
    try {
      final scheme = await ColorScheme.fromImageProvider(provider: cover);
      if (mounted) {
        setState(
          () => tint = Color.lerp(scheme.primary, _musicBackground, .56)!,
        );
      }
    } catch (_) {
      // Keep the default purple tint if the image is unavailable.
    }
  }

  Future<void> _load() async {
    List<Track> tracks;
    var fallback = false;
    try {
      tracks = await player.api!.albumSongs(album.id);
    } catch (error) {
      if (!temporaryFailure(error) &&
          !(error is DioException &&
              error.type == DioExceptionType.unknown &&
              error.response == null)) {
        if (mounted) {
          setState(() {
            songs = [];
            loading = false;
            cached = false;
          });
        }
        return;
      }
      fallback = true;
      tracks = player.tracks.where((t) => t.albumId == album.id).toList()
        ..sort((a, b) {
          final n = (a.number ?? 10000).compareTo(b.number ?? 10000);
          return n == 0 ? a.id.compareTo(b.id) : n;
        });
    }
    if (!mounted) return;
    setState(() {
      songs = tracks;
      cached = fallback;
      loading = false;
    });
  }

  String get artist =>
      widget.item?.artist ??
      album.artist ??
      (songs.isEmpty ? '' : _entry(songs.first).$3);
  bool get active => player.albumId == collectionId;
  bool get playing => active && player.playing;

  String get metadata {
    final year = DateTime.tryParse(widget.album?.date ?? '')?.year;
    final seconds = songs.fold<int>(
      0,
      (sum, song) => sum + (song.seconds ?? 0),
    );
    final minutes = (seconds / 60).round();
    return [
      if (year != null) '$year',
      if (songs.isNotEmpty)
        '${songs.length} ${songs.length == 1 ? "song" : "songs"}',
      if (minutes > 0 && songs.every((t) => t.seconds != null))
        [
          if (minutes >= 60) '${minutes ~/ 60} hr',
          if (minutes % 60 != 0) '${minutes % 60} min',
        ].join(' '),
    ].join('  •  ');
  }

  Future<void> _share(BuildContext ctx, List<String> parts) async {
    final box = ctx.findRenderObject() as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: parts.where((s) => s.isNotEmpty).join(' — '),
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

  void play(int i) {
    if (active && player.tracks[player.index].id == songs[i].id) {
      player.togglePlaying();
    } else {
      player.playAlbum(collectionId, songs, i, title: title);
    }
  }

  Widget controls() {
    final disabled = songs.isEmpty || loading || player.busy;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 16, 8),
      child: Row(
        children: [
          if (widget.personalId == null)
            IconButton(
              tooltip: saved ? 'Unsave $title' : 'Save $title',
              icon: Icon(
                saved
                    ? Icons.check_circle_rounded
                    : Icons.add_circle_outline_rounded,
                color: saved ? _musicAccent : _white,
                size: 28,
              ),
              onPressed: toggleSave,
            ),
          Builder(
            builder: (ctx) => IconButton(
              tooltip: playlist ? 'Share playlist' : 'Share album',
              onPressed: () => _share(ctx, [title, artist]),
              icon: const Icon(Icons.share_outlined),
            ),
          ),
          const Spacer(),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: active && player.shuffle ? _musicAccent : _white,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: (!active && disabled) || songs.length < 2
                ? null
                : () {
                    if (active) {
                      player.toggleShuffle();
                    } else {
                      player.playAlbum(
                        collectionId,
                        songs,
                        0,
                        title: title,
                        shuffled: true,
                      );
                    }
                  },
            icon: const Icon(Icons.shuffle_rounded, size: 21),
            label: const Text('Shuffle', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: playing ? 'Pause collection' : 'Play collection',
            style: IconButton.styleFrom(
              backgroundColor: _musicAccent,
              foregroundColor: _musicBackground,
              disabledBackgroundColor: _musicSurface,
              disabledForegroundColor: _musicMuted,
              fixedSize: const Size.square(52),
            ),
            onPressed: disabled
                ? null
                : () {
                    if (active) {
                      player.togglePlaying();
                    } else {
                      play(0);
                    }
                  },
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 32,
            ),
          ),
        ],
      ),
    );
  }

  Widget header(double height) {
    const actionsHeight = 64.0;
    return SliverAppBar(
      pinned: true,
      automaticallyImplyLeading: false,
      backgroundColor: tint,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      expandedHeight: height + actionsHeight,
      leading: Padding(
        padding: const EdgeInsets.all(7),
        child: IconButton(
          tooltip: widget.item == null ? 'Back' : 'Back to browse',
          style: IconButton.styleFrom(
            backgroundColor: Colors.black45,
            foregroundColor: _white,
          ),
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(actionsHeight),
        child: controls(),
      ),
      flexibleSpace: LayoutBuilder(
        builder: (context, box) {
          final top = MediaQuery.paddingOf(context).top;
          final min = top + kToolbarHeight + actionsHeight;
          final progress = ((box.maxHeight - min) / (height - kToolbarHeight))
              .clamp(0.0, 1.0);
          final fade = (progress * 3).clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                top: -(1 - progress) * height * .36,
                left: 0,
                right: 0,
                height: height + top,
                child: Opacity(
                  opacity: fade,
                  child: Image(
                    image: cover,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.35),
                    errorBuilder: (_, _, _) => _cover('vinyl'),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .35, .78, 1],
                    colors: [
                      Colors.black38,
                      Colors.transparent,
                      Color.lerp(
                        tint,
                        _musicBackground,
                        .58,
                      )!.withValues(alpha: .92),
                      _musicBackground,
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: actionsHeight + 6,
                child: Opacity(
                  opacity: ((progress - .26) * 2.6).clamp(0.0, 1.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          height: 1.12,
                          letterSpacing: -.9,
                          color: _white,
                          shadows: [
                            Shadow(blurRadius: 12, color: Colors.black54),
                          ],
                        ),
                      ),
                      if (artist.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: _bold,
                              fontSize: 14,
                              color: _white,
                            ),
                          ),
                        ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Text(
                            playlist ? 'Playlist' : 'Album',
                            style: const TextStyle(
                              color: _musicMuted,
                              fontSize: 12,
                            ),
                          ),
                          if (metadata.isNotEmpty) ...[
                            const Text(
                              '  •  ',
                              style: TextStyle(color: _musicMuted),
                            ),
                            Expanded(
                              child: Text(
                                metadata,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _musicMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (progress < .3)
                Positioned(
                  top: top,
                  left: 60,
                  right: 60,
                  height: kToolbarHeight,
                  child: Opacity(
                    opacity: 1 - fade,
                    child: Center(
                      child: Text(
                        title,
                        key: const ValueKey('collapsed-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _white,
                          fontSize: 17,
                          fontWeight: _bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget row(BuildContext context, int i) {
    final song = songs[i];
    final current = active && player.tracks[player.index].id == song.id;
    final (art, name, by) = _entry(song);
    final seconds = song.seconds;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      horizontalTitleGap: 12,
      leading: Stack(
        alignment: Alignment.center,
        children: [
          if (song.cover?.isEmpty != false && !playlist)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image(
                image: cover,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _Art(art, 48),
              ),
            )
          else
            _Art(art, 48),
          if (current && playing)
            const CircleAvatar(
              radius: 17,
              backgroundColor: Colors.black54,
              child: Icon(Icons.graphic_eq_rounded, color: _musicAccent),
            ),
        ],
      ),
      title: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: _bold,
          color: current ? _musicAccent : _white,
        ),
      ),
      subtitle: Text(
        by.isEmpty ? artist : by,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _musicMuted, fontSize: 12),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seconds != null)
            Text(
              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}',
              style: const TextStyle(color: _musicMuted, fontSize: 12),
            ),
          PopupMenuButton<String>(
            tooltip: 'More options for $name',
            color: _musicSurface,
            icon: const Icon(Icons.more_vert_rounded, color: _musicMuted),
            onSelected: (value) {
              if (value == 'share') {
                _share(context, [name, by, title]);
              } else if (!player.busy) {
                play(i);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'play',
                enabled: !player.busy,
                child: Text(current && playing ? 'Pause' : 'Play'),
              ),
              const PopupMenuItem(value: 'share', child: Text('Share song')),
            ],
          ),
        ],
      ),
      onTap: player.busy ? null : () => play(i),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final height = math
        .min(size.width * .95, size.height * .52)
        .clamp(226.0, 460.0);
    final suggestions = [
      ..._artistMixes,
      ..._editors,
    ].where((item) => item != widget.item).take(5);
    return Scaffold(
      bottomNavigationBar: _PlayerBar(player, compact: true),
      body: ListenableBuilder(
        listenable: player,
        builder: (context, _) => CustomScrollView(
          slivers: [
            header(height),
            if (loading)
              const SliverToBoxAdapter(child: LinearProgressIndicator())
            else if (widget.album != null && (cached || songs.isEmpty))
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () {
                    setState(() => loading = true);
                    _load();
                  },
                  child: Text(
                    songs.isEmpty
                        ? 'Couldn’t load songs. Retry'
                        : 'Showing cached songs. Retry',
                  ),
                ),
              )
            else if (songs.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('No tracks available for this collection.'),
                ),
              ),
            SliverList.builder(itemCount: songs.length, itemBuilder: row),
            SliverToBoxAdapter(
              child: _Section(
                'You might also like',
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: _inset,
                  child: Row(
                    spacing: 14,
                    children: [
                      for (final item in suggestions)
                        InkWell(
                          onTap: () async {
                            await _showCollection(
                              context,
                              player,
                              widget.session,
                              item: item,
                            );
                            if (mounted) setState(() {});
                          },
                          child: SizedBox(
                            width: 144,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Art(item.art, 144),
                                const SizedBox(height: 7),
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: _bold),
                                ),
                                Text(
                                  item.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _musicMuted,
                                    fontSize: 12,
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
            SliverLayoutBuilder(
              builder: (context, c) {
                // Even a single-track release can collapse the artwork completely.
                final gap =
                    c.viewportMainAxisExtent +
                    height -
                    kToolbarHeight -
                    c.precedingScrollExtent;
                return SliverToBoxAdapter(
                  child: SizedBox(height: math.max(28.0, gap)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
