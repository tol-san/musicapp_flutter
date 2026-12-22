part of 'home_page.dart';

String _listenerName(User user) => user.displayName?.trim().isNotEmpty == true
    ? user.displayName!.trim()
    : user.email.split('@').first;

class _ListenerAvatar extends StatelessWidget {
  const _ListenerAvatar(this.user, this.size, {this.preview});
  final User? user;
  final double size;
  final Uint8List? preview;
  @override
  Widget build(BuildContext context) {
    final name = user == null ? '' : _listenerName(user!);
    final fallback = Center(
      child: name.isEmpty
          ? Icon(Icons.person_rounded, size: size * .58)
          : Text(
              name.characters.first.toUpperCase(),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: size * .42,
                color: const Color(0xff271d37),
              ),
            ),
    );
    final url = user?.avatarUrl;
    final bytes = preview;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xffe0cbff), Color(0xffa586dd)],
          ),
        ),
        child: bytes != null
            ? Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback,
              )
            : url == null || url.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                cacheManager: coverCache,
                fit: BoxFit.cover,
                placeholder: (_, _) => fallback,
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

typedef _ProfileData = (
  List<ArtistCredit>?,
  List<({int id, String name, bool public})>?,
  List<Track>?,
);

Future<List<T>?> _loadShelf<T>(Future<List<T>> Function() load) async {
  try {
    return await load();
  } catch (_) {
    return null;
  }
}

class _ProfileLoad {
  _ProfileLoad(MusicApi api)
    : artists = _loadShelf(api.followedArtists),
      playlists = _loadShelf(api.personalPlaylists),
      recent = _loadShelf(api.recentSongs);

  final started = DateTime.now();
  final Future<List<ArtistCredit>?> artists;
  final Future<List<({int id, String name, bool public})>?> playlists;
  final Future<List<Track>?> recent;

  Future<_ProfileData> read() {
    // Limit the wait from the tap, keeping each completed section available.
    Future<List<T>?> ready<T>(Future<List<T>?> request) =>
        request.timeout(const Duration(seconds: 3), onTimeout: () => null);
    return (ready(artists), ready(playlists), ready(recent)).wait;
  }
}

class _ListenerProfile extends ConsumerStatefulWidget {
  const _ListenerProfile(this.home, this.data);
  final _ProfileData data;
  final _HomePageState home;
  @override
  ConsumerState<_ListenerProfile> createState() => _ListenerProfileState();
}

class _ListenerProfileState extends ConsumerState<_ListenerProfile> {
  MusicApi get api => widget.home.widget.api!;
  bool opening = false;
  Future<void> open(Future<Widget> Function(_Player) buildPage) async {
    if (opening) return;
    final player = widget.home.player;
    if (player == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Music is unavailable. Retry from Home.')),
      );
      return;
    }
    opening = true;
    try {
      final page = await buildPage(player);
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => Theme(data: _musicTheme, child: page),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiError(e))));
      }
    } finally {
      opening = false;
    }
  }

  Future<void> settings(User user) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _musicSurface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Account'),
              subtitle: Text(user.email),
              leading: const Icon(Icons.person_outline),
            ),
            ListTile(
              title: const Text('Creator Studio'),
              leading: const Icon(Icons.graphic_eq_rounded),
              onTap: () => Navigator.pop(ctx, 'studio'),
            ),
            ListTile(
              title: const Text('Sign out'),
              leading: const Icon(Icons.logout_rounded),
              onTap: () => Navigator.pop(ctx, 'logout'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'studio') Navigator.pop(context, true);
    if (action == 'logout') {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    if (user == null) return const SizedBox.shrink();
    final player = widget.home.player;
    return Scaffold(
      backgroundColor: _musicBackground,
      bottomNavigationBar: player == null || player.queue.isEmpty
          ? null
          : _PlayerBar(player, compact: true),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xff624b78),
                        Color(0xff372b49),
                        _musicBackground,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const BackButton(),
                              const Text(
                                'Your profile',
                                style: TextStyle(fontWeight: _bold),
                              ),
                              IconButton(
                                tooltip: 'Settings',
                                onPressed: () => settings(user),
                                icon: const Icon(Icons.settings_outlined),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _ListenerAvatar(user, 122),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                          child: Text(
                            _listenerName(user),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 28,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (user.bio.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(24, 6, 24, 4),
                            child: Text(
                              user.bio,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                height: 1.5,
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => Theme(
                                data: _musicTheme,
                                child: _EditListener(user),
                              ),
                            ),
                          ),
                          child: const Text('Edit profile'),
                        ),
                      ],
                    ),
                  ),
                ),
                _ProfileShelf(
                  'Following',
                  widget.data.$1,
                  api.followedArtists,
                  'Artists you follow will appear here.',
                  (rows) => SizedBox(
                    height: 118,
                    child: ListView.separated(
                      padding: _inset,
                      scrollDirection: Axis.horizontal,
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final a = rows[i];
                        return InkWell(
                          onTap: () => open((p) async {
                            final info =
                                await api.artistProfile(a.id) ??
                                const ArtistProfile();
                            return _ArtistDetails(
                              p,
                              a,
                              info,
                              _artistImageUrl(info, a),
                              initialFollowing: true,
                              onFollow: (value) {
                                if (!mounted) return;
                                setState(() {
                                  if (value) {
                                    if (!rows.any((item) => item.id == a.id)) {
                                      rows.insert(math.min(i, rows.length), a);
                                    }
                                  } else {
                                    rows.removeWhere((item) => item.id == a.id);
                                  }
                                });
                              },
                            );
                          }),
                          child: SizedBox(
                            width: 92,
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 40,
                                  backgroundColor: _musicSurface,
                                  child: ClipOval(
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        const Icon(
                                          Icons.person_rounded,
                                          size: 36,
                                          color: _musicMuted,
                                        ),
                                        _ArtistImage(a.imageUrl, a.name),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  a.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: _bold),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                _ProfileShelf(
                  'Playlists',
                  widget.data.$2,
                  api.personalPlaylists,
                  'Your playlists will appear here.',
                  (rows) => Column(
                    children: [
                      for (final row in rows)
                        ListTile(
                          contentPadding: _inset,
                          leading: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: _musicSurface,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.queue_music_rounded,
                              color: _musicAccent,
                            ),
                          ),
                          title: Text(
                            row.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            row.public ? 'Public playlist' : 'Private playlist',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => open(
                            (p) async => _AlbumPage(
                              p,
                              widget.home.searchSession,
                              item: _Result.playlist(
                                row.name,
                                'vinyl',
                                _listenerName(user),
                                const [],
                              ),
                              personalId: row.id,
                              personalSongs: await api.playlistSongs(row.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                _ProfileShelf(
                  'Recently played',
                  widget.data.$3,
                  api.recentSongs,
                  'Songs you play will appear here.',
                  (rows) => _LibraryShelf(rows.map(_entry).toList(), (i) {
                    if (player == null) return;
                    player.playAlbum(0, rows, i, title: 'Recently played');
                    _open(context, player);
                  }),
                  showCount: false,
                ),
                const SizedBox(height: 18),
                const Divider(color: Colors.white12, indent: 18, endIndent: 18),
                ListTile(
                  leading: const Icon(
                    Icons.graphic_eq_rounded,
                    color: _musicAccent,
                  ),
                  title: const Text('Creator Studio'),
                  subtitle: const Text(
                    'Manage your artist profile and releases',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(context, true),
                ),
                const SafeArea(top: false, child: SizedBox(height: 20)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileShelf<T> extends StatefulWidget {
  const _ProfileShelf(
    this.title,
    this.initial,
    this.load,
    this.empty,
    this.content, {
    this.showCount = true,
  });
  final bool showCount;
  final String title, empty;
  final List<T>? initial;
  final Future<List<T>> Function() load;
  final Widget Function(List<T>) content;
  @override
  State<_ProfileShelf<T>> createState() => _ProfileShelfState<T>();
}

class _ProfileShelfState<T> extends State<_ProfileShelf<T>> {
  late List<T>? rows = widget.initial;
  bool retrying = false;

  Future<void> retry() async {
    setState(() => retrying = true);
    final result = await _loadShelf(widget.load);
    if (!mounted) return;
    setState(() {
      rows = result;
      retrying = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = rows;
    return _Section(
      !widget.showCount || items == null || items.isEmpty
          ? widget.title
          : '${widget.title} · ${items.length}',
      items == null
          ? Padding(
              padding: _inset,
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  onPressed: retrying ? null : retry,
                ),
              ),
            )
          : items.isEmpty
          ? Padding(
              padding: _inset,
              child: Text(
                widget.empty,
                style: const TextStyle(color: _musicMuted),
              ),
            )
          : widget.content(items),
    );
  }
}

class _EditListener extends ConsumerStatefulWidget {
  const _EditListener(this.user);
  final User user;
  @override
  ConsumerState<_EditListener> createState() => _EditListenerState();
}

class _EditListenerState extends ConsumerState<_EditListener> {
  late final name = TextEditingController(text: _listenerName(widget.user));
  late final bio = TextEditingController(text: widget.user.bio);
  Uint8List? photoPreview;
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function(AuthController) task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task(ref.read(authControllerProvider.notifier));
    } catch (e) {
      if (mounted) {
        setState(() => error = e is FormatException ? e.message : apiError(e));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> photo(AuthController auth) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png'],
    );
    if (file == null || !mounted) return;
    final bytes = BytesBuilder(copy: false);
    await for (final part in file.readAsByteStream()) {
      if (bytes.length + part.length > 5 * 1024 * 1024) {
        throw const FormatException('Choose a JPEG or PNG up to 5 MiB.');
      }
      bytes.add(part);
    }
    if (!mounted) return;
    final previous = photoPreview;
    final selected = bytes.takeBytes();
    setState(() => photoPreview = selected);
    try {
      await auth.avatar(selected);
    } catch (_) {
      if (mounted) setState(() => photoPreview = previous);
      rethrow;
    }
  }

  Future<void> removePhoto(AuthController auth) async {
    await auth.avatar(null);
    if (mounted) setState(() => photoPreview = null);
  }

  Future<void> save(AuthController auth) async {
    if (name.text.trim().isEmpty) {
      throw const FormatException('Enter a display name.');
    }
    if (name.text.trim().runes.length > 100 ||
        bio.text.trim().runes.length > 500) {
      throw const FormatException(
        'Use up to 100 characters for your name and 500 for your bio.',
      );
    }
    await auth.editProfile(name.text.trim(), bio.text.trim());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).value;
    return Scaffold(
      backgroundColor: _musicBackground,
      appBar: AppBar(
        backgroundColor: _musicBackground,
        title: const Text('Edit profile'),
        actions: [
          TextButton(
            onPressed: busy ? null : () => run(save),
            child: const Text('Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: _ListenerAvatar(user, 118, preview: photoPreview),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: busy ? null : () => run(photo),
                      child: const Text('Change photo'),
                    ),
                    if (user?.avatarUrl != null)
                      TextButton(
                        onPressed: busy ? null : () => run(removePhoto),
                        child: const Text('Remove photo'),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: name,
                  enabled: !busy,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Display name',
                    filled: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: bio,
                  enabled: !busy,
                  maxLength: 500,
                  minLines: 3,
                  maxLines: 7,
                  decoration: const InputDecoration(
                    labelText: 'Bio',
                    hintText: 'What are you listening to?',
                    alignLabelWithHint: true,
                    filled: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: const TextStyle(color: Color(0xffffb3ba)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
