part of 'home_page.dart';

Future<void> _showCollection(
  BuildContext context,
  _Player player,
  _SearchSession session, {
  Release? album,
  _Result? item,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => Theme(
      data: _musicTheme,
      child: _AlbumPage(player, session, album: album, item: item),
    ),
  ),
);

class _Playlists extends StatelessWidget {
  const _Playlists(this.session, this.open);
  final _SearchSession session;
  final ValueChanged<_Result> open;
  @override
  Widget build(BuildContext context) {
    final items = <_Result>{
      ...session.saved.where((item) => item.kind == 'Playlist'),
      ..._artistMixes,
      ..._discover,
      ..._editors,
      ..._daily,
      ..._catalog.where((item) => item.kind == 'Playlist'),
    }.toList();
    return ListView.builder(
      key: const PageStorageKey('playlists'),
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: items.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return const Padding(
            padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Text(
              'Playlists',
              style: TextStyle(fontSize: 28, fontWeight: _bold),
            ),
          );
        }
        final item = items[i - 1];
        return ListTile(
          contentPadding: _inset,
          leading: _Art(item.art, 56),
          title: Text(item.title, style: const TextStyle(fontWeight: _bold)),
          subtitle: Text(
            item.artist.isEmpty ? 'Playlist' : item.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: session.saved.contains(item)
              ? const Icon(Icons.check_circle, color: _musicAccent)
              : const Icon(Icons.chevron_right_rounded),
          onTap: () => open(item),
        );
      },
    );
  }
}

// Local mixes reuse the playable catalog until playlists have their own API.
List<Track> _mixTracks(_Result item, List<Track> tracks) {
  if (tracks.isEmpty) return [];
  final names = [item.title.split(' Mix').first, ...item.artist.split(', ')]
      .map((s) => s.toLowerCase().split(' and more').first)
      .where((s) => s.isNotEmpty)
      .toList();
  bool matches(Track t) {
    final artist = _entry(t).$3.toLowerCase();
    return names.any(artist.contains);
  }

  final start = _catalog.indexOf(item) % tracks.length;
  final ordered = [...tracks.skip(start), ...tracks.take(start)];
  return [
    ...ordered.where(matches),
    ...ordered.where((t) => !matches(t)),
  ].take(30).toList();
}
