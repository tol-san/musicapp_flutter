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
      final hasProfile =
          photo != null ||
          info.bio.isNotEmpty ||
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
                      if (info.bio.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          info.bio,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        info.bio.isEmpty ? 'Artist details' : 'See more',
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

class _ArtistDetails extends StatelessWidget {
  const _ArtistDetails(this.player, this.lead, this.info, this.photo);
  final _Player player;
  final ArtistCredit lead;
  final ArtistProfile info;
  final String? photo;
  @override
  Widget build(BuildContext context) {
    final count = info.monthlyListeners;
    final facts = <(IconData, String)>[
      if (info.username?.isNotEmpty == true)
        (Icons.alternate_email_rounded, info.username!),
      if (info.firstReleaseYear case final year?)
        (Icons.calendar_month_outlined, 'First release in $year'),
      if (info.trackCount case final n?)
        (
          Icons.music_note_outlined,
          '${_listenerCount(n)} published ${n == 1 ? "track" : "tracks"}',
        ),
      if (info.albumCount case final n?)
        (
          Icons.album_outlined,
          '${_listenerCount(n)} published ${n == 1 ? "album" : "albums"}',
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _musicSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: Text(
          lead.name,
          style: const TextStyle(fontSize: 17, fontWeight: _bold),
        ),
      ),
      bottomNavigationBar: _PlayerBar(
        player,
        compact: true,
        onOpenPlayer: () => Navigator.pop(context),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _ArtistImage(photo, lead.name),
              ),
              if (count != null) ...[
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _listenerCount(count),
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: _bold,
                        letterSpacing: -1,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
                Text(
                  count == 1 ? 'monthly listener' : 'monthly listeners',
                  style: const TextStyle(fontSize: 14, color: _musicMuted),
                ),
              ],
              if (info.bio.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    info.bio,
                    style: const TextStyle(fontSize: 16, height: 1.6),
                  ),
                ),
              if (facts.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 24),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _musicSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Artist details', style: _sectionTitle),
                      for (final (icon, label) in facts)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Row(
                            children: [
                              Icon(icon, color: _musicAccent, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  label,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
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
  }
}
