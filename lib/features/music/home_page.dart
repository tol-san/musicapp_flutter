import 'dart:ui' show ImageFilter, TileMode;
import 'dart:async';
import 'dart:io' show Directory, File;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_session/audio_session.dart' as session;
import 'package:audio_service/audio_service.dart' as media;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart'
    show Listenable, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams;
import 'package:path_provider/path_provider.dart';

import '../../core/network/dio_client.dart';
import '../../core/storage/cover_cache.dart';
import '../auth/data/user.dart';
import '../auth/state/auth_controller.dart';
import 'music_api.dart';
import 'player_title.dart';
part '../search/data/discovery.dart';
part '../search/ui/search_page.dart';
part 'now_playing.dart';
part 'listener.dart';
part 'queue.dart';
part 'album_page.dart';
part 'playlists.dart';
part 'listener_profile.dart';
part 'lyrics_page.dart';
part 'artist_details.dart';
part 'track_options.dart';
part 'music_service.dart';

const _musicBackground = Color(0xff101014);
const _musicSurface = Color(0xff26262e);
const _musicAccent = Color(0xffcfacff);
const _musicMuted = Color(0xffb7b6c1);

final _musicTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: _musicBackground,
  colorScheme: const ColorScheme.dark(
    surface: _musicBackground,
    primary: _musicAccent,
    onPrimary: _musicBackground,
    onSurface: _white,
    onSurfaceVariant: _musicMuted,
  ),
  fontFamily: 'Poppins',
  fontFamilyFallback: const ['GoogleSansKhmer'],
);

const _ink = Color(0xff102838);
const _purple = Color(0xff57058e);
const _white = Colors.white;
const _inset = EdgeInsets.symmetric(horizontal: 18);
const _bold = FontWeight.w600;

typedef _Entry = (String, String, String);
const _recent = [
  ('vinyl', 'Something of Us', 'Playlist'),
  ('ocean', 'Calmness', 'Playlist'),
  ('drive', 'Night Drive', 'Playlist'),
  ('flowers', 'Bloom', 'Album'),
  ('guitar', 'Unplugged', 'Playlist'),
];
const _artists = [
  ('artist5', 'VannDa', ''),
  ('artist3', 'G-Devith', ''),
  ('artist2', 'Tep Boprek', ''),
  ('artist1', 'Kwan', ''),
  ('artist4', 'Suly Pheng', ''),
];
const _mixes = [
  ('pop', 'Pop Mix', 'Sabrina, Dua Lipa'),
  ('chill', 'Chill Mix', 'Keshi, NIKI'),
  ('artist4', 'K-Pop Mix', 'NewJeans, IVE'),
  ('stage', 'Dance Mix', 'Zedd, Kygo'),
];
const _songs = [
  ('pop', 'Monster', 'YOASOBI'),
  ('city', 'Midnight City', 'M83'),
  ('sunset', 'Golden Hour', 'JVKE'),
  ('flowers', 'Every Summertime', 'NIKI'),
];
const _trending = [
  ('stage', 'Time To Rise', 'VannDa, Master Kong Nay'),
  ('live', 'How’s It Taste?', 'VannDa'),
  ('guitar', 'Small World', 'Suly Pheng'),
  ('pop', 'Top of the Lady', 'Tep Boprek'),
];

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.onProfile,
    this.displayName,
    this.listener,
    this.api,
    this.audio,
  });
  final MusicApi? api;
  final AudioPlayer? audio;
  final String? displayName;
  final User? listener;
  final FutureOr<void> Function()? onProfile;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  _Player? player;
  bool failed = false;
  int tab = 0;
  bool get searching => tab == 1;
  void selectTab(int value) => setState(() => tab = value);
  Future<void> openCollection(_Result item) async {
    final current = player;
    if (current == null) return;
    final match = item.kind == 'Album'
        ? albums
              .where((a) => a.title.toLowerCase() == item.title.toLowerCase())
              .firstOrNull
        : null;
    await _showCollection(
      context,
      current,
      searchSession,
      album: match,
      item: match == null ? item : null,
    );
    if (mounted) setState(() {});
  }

  final searchSession = _SearchSession();
  Map<String, List<int>> sections = {};
  @override
  void initState() {
    super.initState();
    if (widget.api == null) {
      player = _Player.preview();
    } else {
      load();
      if (widget.listener != null) _preparedProfile = _ProfileLoad(widget.api!);
    }
  }

  List<Release> albums = [];

  Future<void> loadAlbums(_Player current) async {
    try {
      final releases = await current.api!.publishedAlbums();
      if (mounted && player == current) setState(() => albums = releases);
    } catch (_) {
      // Keep albums from the cached track list available offline.
    }
  }

  Future<void> load() async {
    try {
      final tracks = await widget.api!.published();
      if (mounted) {
        setState(() {
          player = _Player.live(widget.api!, tracks, widget.audio)
            ..librarySession = searchSession;
          albums = {
            for (final album in tracks.map((t) => t.album).whereType<Release>())
              album.id: album,
          }.values.toList();
        });
        if (tracks.isNotEmpty) {
          unawaited(loadAlbums(player!));
          try {
            final data = await widget.api!.homeSongs();
            if (mounted) setState(() => sections = data);
          } catch (_) {
            /* The track list remains playable while Home is unavailable. */
          }
        }
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  String? get displayName => widget.listener?.displayName ?? widget.displayName;
  _ProfileLoad? _preparedProfile;
  bool _openingProfile = false;

  @override
  void didUpdateWidget(HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listener?.id != widget.listener?.id ||
        oldWidget.api != widget.api) {
      _preparedProfile = null;
    }
  }

  Future<void> _profile() async {
    if (_openingProfile || widget.api == null) return;
    _openingProfile = true;
    final cached = _preparedProfile;
    if (cached == null ||
        DateTime.now().difference(cached.started) >
            const Duration(seconds: 30)) {
      _preparedProfile = _ProfileLoad(widget.api!);
    }
    final pending = _preparedProfile!;
    final data = await pending.read();
    _openingProfile = false;
    if (!mounted ||
        tab != 0 ||
        pending != _preparedProfile ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _preparedProfile = null;
    final studio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            Theme(data: _musicTheme, child: _ListenerProfile(this, data)),
      ),
    );
    if (!mounted) return;
    if (studio == true) {
      await _studio();
    } else {
      setState(() {});
    }
  }

  Future<void> _studio() async {
    final api = widget.api;
    api?.pauseListener = () {
      if (mounted && player?.playing == true) player?.togglePlaying();
    };
    try {
      await widget.onProfile?.call();
    } finally {
      api?.pauseListener = null;
    }
    if (!mounted || api == null || !api.catalogChanged) return;
    // Leave an active listener queue undisturbed.
    if (player?.playing == true || player?.busy == true) return;
    api.catalogChanged = false;
    setState(() {
      player?.dispose();
      player = null;
      failed = false;
      sections = {};
    });
    await load();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: _musicTheme,
    child: Scaffold(
      bottomNavigationBar: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
          systemNavigationBarContrastEnforced: false,
        ),
        child: _PlayerBar(player, tab: tab, onTab: selectTab),
      ),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: tab == 2
                  ? _Playlists(searchSession, openCollection)
                  : searching
                  ? _MusicSearch(
                      onCollection: openCollection,
                      session: searchSession,
                      onHome: () => selectTab(0),
                    )
                  : ListView(
                      key: const PageStorageKey('music-home'),
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      children: [
                        Padding(
                          padding: _inset,
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: widget.listener == null
                                    ? 'Creator Studio'
                                    : 'Your profile',
                                onPressed: widget.listener != null
                                    ? _profile
                                    : widget.onProfile == null
                                    ? null
                                    : _studio,
                                padding: EdgeInsets.zero,
                                icon: _ListenerAvatar(widget.listener, 38),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (displayName?.trim().isNotEmpty == true)
                                      Text(
                                        'Hello $displayName',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _musicAccent,
                                          fontSize: 12,
                                          fontWeight: _bold,
                                        ),
                                      ),
                                    const Text(
                                      'What’s your vibe today?',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: _bold,
                                        color: _white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: Colors.white12,
                        ),
                        if (widget.api != null)
                          if (failed || player?.queue.isEmpty == true)
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                children: [
                                  Text(
                                    failed
                                        ? 'Couldn’t load music.'
                                        : 'No published songs yet.',
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        failed = false;
                                        player?.dispose();
                                        player = null;
                                      });
                                      load();
                                    },
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          else if (player == null)
                            const LinearProgressIndicator()
                          else
                            ValueListenableBuilder(
                              valueListenable: widget.api!.albumPreviews,
                              builder: (_, _, _) => _Library(
                                player!,
                                sections,
                                albums,
                                searchSession,
                              ),
                            )
                        else ...[
                          const _Section('Recently Played', _Shelf(_recent)),
                          const _Section('New Releases', _Release()),
                          const _Section(
                            'Your Favorite Artists',
                            _Shelf(_artists, artists: true),
                          ),
                          const _Section(
                            'Your Top Mixes',
                            _Shelf(_mixes, mixes: true),
                          ),
                          const _Section(
                            'Recommended for You',
                            _Tracks(_songs),
                          ),
                          const _Section(
                            'Trending in Cambodia',
                            _Tracks(_trending, ranked: true),
                          ),
                          const _Section(
                            'Made for You',
                            _Shelf([
                              ('clouds', 'Fresh Finds', ''),
                              ('road', 'On Repeat', ''),
                              ('live', 'Weekend Hits', ''),
                              ('stage', 'After Hours', ''),
                            ]),
                          ),
                          const _Section(
                            'Because You Like VannDa',
                            _Shelf([
                              ('city', 'Khmer Hip-Hop', ''),
                              ('artist5', 'VannDa Radio', ''),
                              ('neon', 'Phnom Penh', ''),
                              ('vinyl', 'Rap Classics', ''),
                            ]),
                          ),
                          const _Section('Mood & Activity', _Moods()),
                          const _Section(
                            'Albums You Might Like',
                            _Shelf([
                              ('mountain', 'Horizons', ''),
                              ('flowers', 'Wildflower', ''),
                              ('forest', 'In the Woods', ''),
                              ('ocean', 'Blue Hour', ''),
                            ]),
                          ),
                          const _Section(
                            'Discover Something New',
                            _Tracks([
                              ('chill', 'Soft Spot', 'Keshi'),
                              ('drive', 'Drive', 'Oh Wonder'),
                              ('ocean', 'Ocean Eyes', 'Billie Eilish'),
                            ]),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Art extends StatelessWidget {
  const _Art(this.id, this.size, {this.round = false});
  final String id;
  final double size;
  final bool round;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(round ? size / 2 : 8),
    child: SizedBox.square(dimension: size, child: _cover(id)),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.child);
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 9),
        child: Text(
          title,
          style: const TextStyle(fontSize: 19, fontWeight: _bold),
        ),
      ),
      child,
    ],
  );
}

class _Shelf extends StatelessWidget {
  const _Shelf(this.entries, {this.artists = false, this.mixes = false});
  final List<_Entry> entries;
  final bool artists, mixes;
  @override
  Widget build(BuildContext context) {
    final double size = artists ? 102 : 122;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: _inset,
      child: Row(
        spacing: 12,
        children: [
          for (final (id, title, subtitle) in entries)
            SizedBox(
              width: size,
              child: Column(
                spacing: 6,
                children: [
                  if (mixes)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        children: [
                          _Art(id, size),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Colors.black54, Colors.transparent],
                                ),
                                border: Border(
                                  bottom: BorderSide(
                                    width: 6,
                                    color: switch (id) {
                                      'pop' => const Color(0xffff777d),
                                      'chill' => const Color(0xffffef76),
                                      _ => const Color(0xff79efb3),
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 10,
                            left: 9,
                            right: 4,
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: _white,
                                fontWeight: _bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _Art(id, size, round: artists),
                  Text(
                    mixes ? subtitle : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: mixes ? 12 : 13,
                      color: mixes ? _musicMuted : _white,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Release extends StatelessWidget {
  const _Release();
  @override
  Widget build(BuildContext context) => Padding(
    padding: _inset,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: _musicSurface,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Image.asset(
                  'assets/images/home/dance.jpg',
                  fit: BoxFit.cover,
                  height: 144,
                ),
              ),
              const Expanded(
                flex: 3,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'I Don’t Miss You',
                        style: TextStyle(
                          fontSize: 17,
                          color: _white,
                          fontWeight: _bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Last of Us · Album',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      Spacer(),
                      SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(Icons.favorite_border_rounded, color: _white),
                          Icon(
                            Icons.play_circle_fill_rounded,
                            color: _white,
                            size: 36,
                          ),
                        ],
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
  );
}

class _Tracks extends StatelessWidget {
  const _Tracks(this.entries, {this.ranked = false});
  final List<_Entry> entries;
  final bool ranked;
  @override
  Widget build(BuildContext context) => Padding(
    padding: _inset,
    child: Column(
      spacing: 12,
      children: [
        for (final (i, (id, title, artist)) in entries.indexed)
          Row(
            spacing: 12,
            children: [
              if (ranked)
                Text(
                  '0${i + 1}',
                  style: const TextStyle(
                    fontWeight: _bold,
                    color: _musicAccent,
                  ),
                ),
              _Art(id, 48),
              Expanded(child: _Labels(title, artist)),
              const Icon(Icons.more_horiz_rounded, color: _musicMuted),
            ],
          ),
      ],
    ),
  );
}

class _Labels extends StatelessWidget {
  const _Labels(this.title, this.subtitle, {this.light = false});
  final String title, subtitle;
  final bool light;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: _bold, color: _white),
      ),
      Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: light ? Colors.white70 : _musicMuted,
        ),
      ),
    ],
  );
}

class _Moods extends StatelessWidget {
  const _Moods();
  @override
  Widget build(BuildContext context) => Padding(
    padding: _inset,
    child: GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.5,
      children: [
        for (final (id, title) in const [
          ('forest', 'Focus'),
          ('ocean', 'Chill'),
          ('drive', 'Driving'),
          ('stage', 'Party'),
        ])
          Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              image: DecorationImage(
                image: AssetImage('assets/images/home/$id.jpg'),
                fit: BoxFit.cover,
                colorFilter: const ColorFilter.mode(
                  Colors.black45,
                  BlendMode.darken,
                ),
              ),
            ),
            child: Text(
              title,
              style: const TextStyle(
                color: _white,
                fontSize: 16,
                fontWeight: _bold,
              ),
            ),
          ),
      ],
    ),
  );
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar(
    this.current, {
    this.compact = false,
    this.onOpenPlayer,
    this.tab = 0,
    this.onTab,
  });
  final _Player? current;
  final VoidCallback? onOpenPlayer;
  final int tab;
  final ValueChanged<int>? onTab;
  final bool compact;
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Color(0xff1d1c24),
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (current case final player? when player.queue.isNotEmpty)
            ListenableBuilder(
              listenable: player,
              builder: (context, _) {
                final (art, title, artist) = player.track;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap:
                                  onOpenPlayer ?? () => _open(context, player),
                              child: Row(
                                spacing: 10,
                                children: [
                                  _CoverHero(
                                    player: player,
                                    child: SizedBox.square(
                                      dimension: 44,
                                      child: ClipOval(
                                        child: _PlayerArtwork(art),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: _SongDetails(
                                      player.index,
                                      child: _Labels(
                                        title,
                                        player.error ?? artist,
                                        light: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _Control(
                            'Previous',
                            Icons.skip_previous_rounded,
                            player.previous,
                            size: 27,
                          ),
                          _Control(
                            player.playing ? 'Pause' : 'Play',
                            player.playing
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_fill_rounded,
                            player.togglePlaying,
                            size: 40,
                          ),
                          _Control(
                            'Next',
                            Icons.skip_next_rounded,
                            player.next,
                            size: 27,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          if (!compact) ...[
            if (current?.queue.isNotEmpty == true)
              const Divider(height: 1, thickness: 1, color: Colors.white24),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final (index, (icon, title)) in const [
                    (Icons.home_rounded, 'Home'),
                    (Icons.search_rounded, 'Search'),
                    (Icons.library_music_outlined, 'Playlist'),
                  ].indexed)
                    Expanded(
                      child: Semantics(
                        selected: index == tab,
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTab?.call(index),
                          child: Column(
                            children: [
                              Icon(
                                icon,
                                size: 26,
                                color: index == tab
                                    ? _musicAccent
                                    : Colors.white70,
                              ),
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: index == tab
                                      ? _musicAccent
                                      : Colors.white70,
                                  fontWeight: index == tab
                                      ? _bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
