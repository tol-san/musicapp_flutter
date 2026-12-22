part of '../../music/home_page.dart';

const _searchHint = 'Artists, songs, or albums';

typedef _Category = (String, String, Color);
const _featured = <_Category>[
  ('New releases', 'vinyl', Color(0xffbe1769)),
  ('Charts', 'stage', Color(0xff5937b8)),
  ('Made for you', 'chill', Color(0xff006b63)),
  ('Khmer hits', 'live', Color(0xffc14717)),
];
const _genres = <_Category>[
  ('Pop', 'pop', Color(0xffac2362)),
  ('Hip-Hop', 'city', Color(0xff3058ab)),
  ('K-Pop', 'artist4', Color(0xff7930ab)),
  ('Dance', 'dance', Color(0xffb43128)),
  ('Indie', 'flowers', Color(0xff14705e)),
  ('Acoustic', 'guitar', Color(0xff945022)),
];
const _moods = <_Category>[
  ('Chill', 'ocean', Color(0xff14698b)),
  ('Focus', 'forest', Color(0xff3e6837)),
  ('Party', 'neon', Color(0xff932b8b)),
  ('Night drive', 'drive', Color(0xff373c80)),
];

class _Result {
  const _Result(this.title, this.kind, this.art, this.tags, [this.artist = '']);
  const _Result.playlist(this.title, this.art, this.artist, this.tags)
    : kind = 'Playlist';
  final String title, kind, art, artist;
  final List<String> tags;
}

const _catalog = [
  _Result('VannDa', 'Artist', 'artist5', ['Khmer hits', 'Hip-Hop']),
  _Result('Time To Rise', 'Song', 'stage', [
    'Khmer hits',
    'Hip-Hop',
    'Charts',
  ], 'VannDa, Master Kong Nay'),
  _Result('SKULL the Album', 'Album', 'vinyl', [
    'Hip-Hop',
    'Khmer hits',
  ], 'VannDa'),
  _Result('Khmer Hip-Hop', 'Playlist', 'city', [
    'Khmer hits',
    'Hip-Hop',
    'Made for you',
  ], 'VannDa, G-Devith'),
  _Result('Suly Pheng', 'Artist', 'artist4', ['Acoustic', 'Khmer hits']),
  _Result('Small World', 'Song', 'guitar', [
    'Acoustic',
    'Chill',
    'Khmer hits',
  ], 'Suly Pheng'),
  _Result('NIKI', 'Artist', 'artist2', ['Indie', 'Pop']),
  _Result('Every Summertime', 'Song', 'flowers', [
    'Pop',
    'Indie',
    'Chill',
  ], 'NIKI'),
  _Result('Midnight City', 'Song', 'city', [
    'Indie',
    'Dance',
    'Night drive',
  ], 'M83'),
  _Result('K-Pop Mix', 'Playlist', 'artist4', [
    'K-Pop',
    'Dance',
    'Made for you',
  ], 'NewJeans, IVE'),
  _Result('Calmness', 'Playlist', 'ocean', ['Focus', 'Chill', 'Made for you']),
  _Result('In the Woods', 'Album', 'forest', ['Focus', 'Acoustic']),
  _Result('Weekend Hits', 'Playlist', 'dance', [
    'Charts',
    'Party',
    'New releases',
  ]),
  ..._discover,
  ..._editors,
  ..._personal,
  ..._releases,
  ..._charts,
  ..._daily,
  ..._spotlight,
  ..._artistMixes,
  ..._extraPlaylists,
];

class _SearchSession {
  final recent = [
    _catalog[0],
    _catalog[1],
    _catalog[3],
    _catalog[7],
    _catalog[2],
  ];
  final saved = <_Result>{};
  final savedAlbums = <int>{};
}

class _MusicSearch extends StatefulWidget {
  const _MusicSearch({
    required this.onHome,
    required this.session,
    required this.onCollection,
  });
  final ValueChanged<_Result> onCollection;
  final _SearchSession session;
  final VoidCallback onHome;
  @override
  State<_MusicSearch> createState() => _MusicSearchState();
}

class _MusicSearchState extends State<_MusicSearch> {
  final input = TextEditingController();
  final focus = FocusNode();
  List<_Result> get recent => widget.session.recent;
  Set<_Result> get saved => widget.session.saved;
  bool editing = false;
  bool expanded = false;
  String filter = 'All';

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  void open([String value = '']) {
    setState(() {
      editing = true;
      filter = 'All';
      input.text = value;
    });
    if (value.isEmpty) {
      focus.requestFocus();
    } else {
      focus.unfocus();
    }
  }

  void select(_Result item) {
    recent.remove(item);
    recent.insert(0, item);
    if (item.kind == 'Playlist' || item.kind == 'Album') {
      focus.unfocus();
      widget.onCollection(item);
    } else {
      open(item.title);
    }
  }

  void back() {
    if (!editing) return widget.onHome();
    focus.unfocus();
    setState(() => editing = false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) back();
    },
    child: Column(
      children: [
        searchBar(),
        Expanded(
          child: editing
              ? results()
              : CustomScrollView(
                  key: const PageStorageKey('search-browse'),
                  slivers: [
                    SliverList.list(
                      children: [
                        shelf('Discover new music', _discover),
                        shelf('Playlists from our editors', _editors),
                        _Section(
                          'Browse all',
                          tiles([
                            ..._featured,
                            ..._genres,
                            ..._moods,
                            if (expanded) ..._extraCategories,
                          ]),
                        ),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: OutlinedButton(
                              onPressed: () =>
                                  setState(() => expanded = !expanded),
                              child: Text(
                                expanded
                                    ? 'Show fewer categories'
                                    : 'Explore all categories',
                              ),
                            ),
                          ),
                        ),
                        shelf('Uniquely yours', _personal),
                        shelf(
                          'Hand-picked new releases',
                          _releases,
                          style: _CoverStyle.release,
                        ),
                        shelf(
                          'Featured Charts',
                          _charts,
                          style: _CoverStyle.chart,
                        ),
                        shelf(
                          'Your Daily Mixes',
                          _daily,
                          style: _CoverStyle.mix,
                        ),
                        shelf('Women in music', _spotlight),
                        shelf(
                          'Your Artist Mixes',
                          _artistMixes,
                          style: _CoverStyle.mix,
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    ),
  );

  Widget searchBar() {
    const radius = BorderRadius.all(Radius.circular(28));
    const textStyle = TextStyle(
      fontSize: 15,
      fontWeight: _bold,
      color: _musicBackground,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Material(
        color: _white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: editing
            ? TextField(
                controller: input,
                focusNode: focus,
                style: textStyle,
                cursorColor: _purple,
                keyboardAppearance: Brightness.dark,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {
                  if (input.text.trim().isEmpty) filter = 'All';
                }),
                decoration: InputDecoration(
                  hintText: _searchHint,
                  hintStyle: textStyle.copyWith(
                    color: const Color(0xff62606b),
                    fontWeight: FontWeight.normal,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  prefixIcon: IconButton(
                    onPressed: back,
                    tooltip: 'Back to browse',
                    color: _musicBackground,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  suffixIcon: input.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: open,
                          color: _musicBackground,
                          icon: const Icon(Icons.cancel_rounded),
                        ),
                ),
              )
            : InkWell(
                onTap: open,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Row(
                    spacing: 12,
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 26,
                        color: _musicBackground,
                      ),
                      Expanded(child: Text(_searchHint, style: textStyle)),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget shelf(
    String title,
    List<_Result> items, {
    _CoverStyle style = _CoverStyle.playlist,
  }) => _Section(
    title,
    LayoutBuilder(
      builder: (context, box) {
        final width = (box.maxWidth * .405).clamp(136.0, 186.0);
        return SingleChildScrollView(
          key: PageStorageKey(title),
          scrollDirection: Axis.horizontal,
          padding: _inset,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              for (final (i, item) in items.indexed)
                SizedBox(
                  width: width,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => select(item),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DiscoveryCover(item, style, i, width),
                        const SizedBox(height: 7),
                        if (style == _CoverStyle.release)
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: _bold),
                          ),
                        Text(
                          item.artist,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: _musicMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );

  Widget tiles(List<_Category> categories) => Padding(
    padding: _inset,
    child: GridView.count(
      shrinkWrap: true,
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      mainAxisExtent: 88,
      children: [
        for (final (title, art, color) in categories)
          Material(
            color: color,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => open(title),
              child: Stack(
                children: [
                  Positioned(
                    right: -10,
                    bottom: -6,
                    child: Transform.rotate(
                      angle: .32,
                      child: Material(
                        elevation: 6,
                        borderRadius: BorderRadius.circular(8),
                        child: _Art(art, 66),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 11,
                    top: 10,
                    right: 56,
                    child: Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _white,
                        fontWeight: _bold,
                        fontSize: 15,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget results() {
    final query = input.text.trim().toLowerCase();
    final recents = query.isEmpty;
    final items = recents
        ? recent
        : _catalog
              .where(
                (item) =>
                    (filter == 'All' || filter == '${item.kind}s') &&
                    [
                      item.title,
                      item.artist,
                      ...item.tags,
                    ].any((s) => s.toLowerCase().contains(query)),
              )
              .toList();
    return Column(
      children: [
        if (recents)
          Padding(
            padding: _inset,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Recents',
                    style: TextStyle(fontWeight: _bold, fontSize: 19),
                  ),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(recent.clear),
                    child: const Text('Clear all'),
                  ),
              ],
            ),
          )
        else
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: _inset,
              children: [
                for (final name in [
                  'All',
                  'Songs',
                  'Artists',
                  'Albums',
                  'Playlists',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(name),
                      selected: filter == name,
                      showCheckmark: false,
                      selectedColor: _musicAccent,
                      backgroundColor: _musicSurface,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        color: filter == name ? _musicBackground : _white,
                      ),
                      onSelected: (_) => setState(() => filter = name),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    recents ? 'No recent searches' : 'No music found',
                    style: const TextStyle(fontWeight: _bold),
                  ),
                )
              : ListView.builder(
                  key: ValueKey((query, filter)),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: items.length,
                  itemBuilder: (_, index) {
                    final item = items[index];
                    final added = saved.contains(item);
                    return ListTile(
                      leading: _Art(item.art, 50, round: item.kind == 'Artist'),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: _bold),
                      ),
                      subtitle: Text(
                        [
                          item.kind,
                          if (item.artist.isNotEmpty) item.artist,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => select(item),
                      trailing: recents
                          ? IconButton(
                              tooltip: 'Remove ${item.title}',
                              onPressed: () =>
                                  setState(() => recent.remove(item)),
                              icon: const Icon(Icons.close),
                            )
                          : IconButton(
                              tooltip: added
                                  ? 'Unsave ${item.title}'
                                  : 'Save ${item.title}',
                              onPressed: () => setState(() {
                                if (!saved.add(item)) saved.remove(item);
                              }),
                              icon: Icon(
                                added
                                    ? Icons.check_circle
                                    : Icons.add_circle_outline,
                                color: added ? _musicAccent : _musicMuted,
                              ),
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

enum _CoverStyle { playlist, release, chart, mix }

class _DiscoveryCover extends StatelessWidget {
  const _DiscoveryCover(this.item, this.style, this.index, this.size);
  final _Result item;
  final _CoverStyle style;
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (style == _CoverStyle.release) return _Art(item.art, size);
    final chart = style == _CoverStyle.chart;
    final mix = style == _CoverStyle.mix;
    final accent = const [
      Color(0xff98f5d5),
      Color(0xffffe36d),
      Color(0xfffcb1dc),
      Color(0xffb4e2ff),
    ][index % 4];
    final color = const [
      Color(0xff5422b5),
      Color(0xffd12d54),
      Color(0xff00636b),
      Color(0xff134b87),
    ][index % 4];
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!chart) _Art(item.art, size),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: chart
                      ? [color, Color.lerp(color, Colors.black, .40)!]
                      : [Colors.black38, Colors.transparent],
                ),
              ),
            ),
            if (!chart && !mix)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .38, 1],
                    colors: [
                      Colors.transparent,
                      Colors.transparent,
                      color.withValues(alpha: .94),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 10,
              top: 10,
              child: Icon(
                chart ? Icons.trending_up_rounded : Icons.graphic_eq_rounded,
                color: _white,
                size: 22,
              ),
            ),
            Positioned(
              bottom: mix ? 12 : 10,
              left: mix ? 0 : 10,
              right: mix ? 0 : 10,
              child: Container(
                color: mix ? accent : null,
                padding: mix
                    ? const EdgeInsets.symmetric(horizontal: 8, vertical: 5)
                    : null,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    mix
                        ? item.title
                        : item.title.replaceFirst(RegExp(r' (?=[^ ]+$)'), '\n'),
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w600,
                      letterSpacing: -.7,
                      fontSize: mix
                          ? 18
                          : chart
                          ? 29
                          : 24,
                      height: 1.06,
                      color: mix ? _ink : _white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
