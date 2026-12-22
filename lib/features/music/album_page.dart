part of 'home_page.dart';

class _AlbumPage extends StatefulWidget {
  const _AlbumPage(this.album, this.player);
  final Release album;
  final _Player player;
  @override
  State<_AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<_AlbumPage> {
  Release get album => widget.album;
  _Player get player => widget.player;
  late final ImageProvider cover;
  Color tint = const Color(0xffd6bcf0);
  List<Track> songs = [];
  bool loading = true, cached = false;

  @override
  void initState() {
    super.initState();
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
        setState(() => tint = Color.lerp(scheme.primary, _white, .52)!);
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
    } catch (_) {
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
      album.artist ?? (songs.isEmpty ? '' : _entry(songs.first).$3);
  bool get active => player.albumId == album.id;
  bool get playing => active && player.playing;

  String get metadata {
    final year = DateTime.tryParse(album.date ?? '')?.year;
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

  Widget _header(double size) => SliverAppBar(
    pinned: true,
    expandedHeight: size + 76,
    backgroundColor: _white,
    surfaceTintColor: Colors.transparent,
    foregroundColor: _ink,
    leading: const BackButton(),
    actions: [
      Builder(
        builder: (ctx) => IconButton(
          tooltip: 'Share album',
          onPressed: () => _share(ctx, [album.title, artist]),
          icon: const Icon(Icons.ios_share_rounded),
        ),
      ),
    ],
    flexibleSpace: LayoutBuilder(
      builder: (context, constraints) {
        final collapsed =
            constraints.maxHeight <=
            MediaQuery.paddingOf(context).top + kToolbarHeight + 12;
        return FlexibleSpaceBar(
          centerTitle: true,
          titlePadding: const EdgeInsets.symmetric(
            horizontal: 64,
            vertical: 15,
          ),
          title: collapsed
              ? Text(
                  album.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: _bold,
                    color: _ink,
                  ),
                )
              : null,
          background: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [tint, _white],
              ),
            ),
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.only(bottom: 18),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: tint.withValues(alpha: .65),
                    blurRadius: 24,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image(
                  image: cover,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _cover('vinyl'),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _controls() {
    final disabled = songs.isEmpty || loading || (active && player.busy);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _purple,
                foregroundColor: _white,
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: disabled
                  ? null
                  : () {
                      if (active) {
                        player.togglePlaying();
                      } else {
                        player.playAlbum(album.id, songs, 0);
                      }
                    },
              icon: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 26,
              ),
              label: Text(playing ? 'Pause' : 'Play'),
            ),
          ),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _purple,
                backgroundColor: active && player.shuffle
                    ? const Color(0xfff2e7fc)
                    : _white,
                side: const BorderSide(color: Color(0xffd6bde6)),
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: disabled || songs.length < 2
                  ? null
                  : () {
                      if (active) {
                        player.toggleShuffle();
                      } else {
                        player.playAlbum(album.id, songs, 0, shuffled: true);
                      }
                    },
              icon: const Icon(Icons.shuffle_rounded),
              label: const Text('Shuffle'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, int i) {
    final song = songs[i];
    final current = active && player.tracks[player.index].id == song.id;
    final (_, title, by) = _entry(song);
    final seconds = song.seconds;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 18, right: 6),
      minLeadingWidth: 22,
      horizontalTitleGap: 10,
      selected: current,
      selectedColor: _purple,
      selectedTileColor: const Color(0xfff7f0fc),
      leading: SizedBox(
        width: 24,
        child: Center(
          child: current && playing
              ? const Icon(Icons.graphic_eq_rounded, color: _purple)
              : Text(
                  '${song.number ?? i + 1}',
                  style: TextStyle(color: current ? _purple : Colors.blueGrey),
                ),
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: _bold, fontSize: 15),
      ),
      subtitle: Text(
        by.isEmpty ? artist : by,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (seconds != null)
            Text(
              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}',
              style: const TextStyle(color: Colors.blueGrey, fontSize: 12),
            ),
          IconButton(
            tooltip: 'Share $title',
            icon: const Icon(Icons.share_outlined, size: 19),
            onPressed: () => _share(context, [title, by, album.title]),
          ),
        ],
      ),
      onTap: active && player.busy
          ? null
          : () {
              if (current) {
                player.togglePlaying();
              } else {
                player.playAlbum(album.id, songs, i);
              }
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * .59)
        .clamp(150.0, 280.0)
        .toDouble();
    return Scaffold(
      backgroundColor: _white,
      bottomNavigationBar: _PlayerBar(player, compact: true),
      body: ListenableBuilder(
        listenable: player,
        builder: (context, _) => CustomScrollView(
          slivers: [
            _header(size),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  children: [
                    Text(
                      album.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 25,
                        height: 1.22,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    if (artist.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          artist,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: _bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    if (metadata.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          metadata,
                          style: const TextStyle(
                            color: Colors.blueGrey,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    _controls(),
                    if (loading)
                      const LinearProgressIndicator()
                    else if (cached || songs.isEmpty)
                      TextButton(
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
                  ],
                ),
              ),
            ),
            SliverList.builder(itemCount: songs.length, itemBuilder: _row),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }
}
