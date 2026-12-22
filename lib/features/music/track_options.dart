part of 'home_page.dart';

enum _TrackAction {
  share,
  playlist,
  enqueue,
  queue,
  album,
  radio,
  credits,
  play,
}

Future<T?> _songSheet<T>(
  BuildContext context,
  List<Widget> Function(BuildContext) rows,
) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  backgroundColor: _queueSurface,
  barrierColor: Colors.black.withValues(alpha: .68),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
  ),
  builder: (ctx) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: ListTileTheme(
        data: const ListTileThemeData(
          iconColor: Colors.white70,
          textColor: _white,
          horizontalTitleGap: 14,
          contentPadding: EdgeInsets.symmetric(horizontal: 16),
          titleTextStyle: TextStyle(
            fontFamily: 'Poppins',
            color: _white,
            fontSize: 15,
          ),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: rows(ctx)),
      ),
    ),
  ),
);

extension _ArtistTrackOptions on _ArtistDetailsState {
  Future<void> trackOptions(Track song, VoidCallback play) async {
    final (art, name, artist) = _entry(song);
    final by = artist.isEmpty ? lead.name : artist;
    final album = song.album;
    final current =
        player.tracks.isNotEmpty && player.tracks[player.index].id == song.id;
    final action = await _songSheet<_TrackAction>(context, (ctx) {
      Widget option(
        _TrackAction value,
        IconData icon,
        String label, {
        bool enabled = true,
      }) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        enabled: enabled,
        onTap: enabled ? () => Navigator.pop(ctx, value) : null,
      );
      return [
        ListTile(
          leading: _Art(art, 48),
          title: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Text(
            [by, if (album != null) album.title].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        const Divider(color: Colors.white12, height: 16),
        option(_TrackAction.share, Icons.share_outlined, 'Share'),
        option(
          _TrackAction.playlist,
          Icons.add_circle_outline_rounded,
          'Add to playlist',
        ),
        option(
          _TrackAction.enqueue,
          Icons.playlist_add_rounded,
          'Add to Queue',
          enabled: !current && !player.busy,
        ),
        if (player.queue.isNotEmpty)
          option(_TrackAction.queue, Icons.queue_music_rounded, 'Go to Queue'),
        if (album != null)
          option(_TrackAction.album, Icons.album_outlined, 'Go to album'),
        option(
          _TrackAction.radio,
          Icons.sensors_rounded,
          'Go to song radio',
          enabled: !player.busy,
        ),
        option(
          _TrackAction.credits,
          Icons.library_music_outlined,
          'View song credits',
        ),
        if (current && player.playing)
          option(
            _TrackAction.play,
            Icons.pause_rounded,
            'Pause',
            enabled: !player.busy,
          )
        else
          option(
            _TrackAction.play,
            Icons.play_arrow_rounded,
            'Play',
            enabled: !player.busy,
          ),
      ];
    });
    if (!mounted || action == null) return;
    void message(String text) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(text)));
      }
    }

    try {
      switch (action) {
        case _TrackAction.share:
          await share('$name — $by');
        case _TrackAction.playlist:
          await choosePlaylist(song);
        case _TrackAction.enqueue:
          if (player.busy) return;
          player.queueNext(song);
          message('Added to queue');
        case _TrackAction.queue:
          _showQueue(context, player);
        case _TrackAction.album:
          if (album != null) {
            await _showCollection(
              context,
              player,
              player.librarySession,
              album: album,
            );
          }
        case _TrackAction.radio:
          final related = await api.similarTracks(song.id);
          if (!mounted ||
              ModalRoute.of(context)?.isCurrent != true ||
              player.busy) {
            return;
          }
          if (related.isEmpty) {
            message('No similar songs available.');
            return;
          }
          player.playAlbum(0, [song, ...related], 0, title: '$name Radio');
          _showQueue(context, player);
        case _TrackAction.credits:
          await _songSheet<void>(
            context,
            (_) => [
              ListTile(
                leading: _Art(art, 48),
                title: Text(name),
                subtitle: const Text('Song credits'),
              ),
              const Divider(color: Colors.white12),
              if (song.credits.isEmpty)
                ListTile(title: Text(by), subtitle: const Text('Artist')),
              for (final credit in song.credits)
                ListTile(title: Text(credit.name), subtitle: Text(credit.role)),
            ],
          );
        case _TrackAction.play:
          if (!player.busy) play();
      }
    } catch (e) {
      message(apiError(e));
    }
  }

  Future<void> choosePlaylist(Track song) async {
    final playlists = await api.personalPlaylists();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final selected = await _songSheet<int>(
      context,
      (ctx) => [
        const ListTile(title: Text('Add to playlist', style: _sectionTitle)),
        ListTile(
          leading: const Icon(Icons.add_rounded),
          title: const Text('New playlist'),
          onTap: () => Navigator.pop(ctx, 0),
        ),
        for (final row in playlists)
          ListTile(
            leading: const Icon(Icons.queue_music_rounded),
            title: Text(row.name),
            onTap: () => Navigator.pop(ctx, row.id),
          ),
      ],
    );
    if (!mounted || selected == null) return;
    var id = selected;
    if (id == 0) {
      var name = '';
      final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('New playlist'),
          content: TextField(
            autofocus: true,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Playlist name'),
            onChanged: (value) => name = value.trim(),
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) Navigator.pop(ctx, value.trim());
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                if (name.isNotEmpty) Navigator.pop(ctx, name);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      );
      if (result == null || !mounted) return;
      id = await api.createPlaylist(result);
    }
    await api.addPlaylistTrack(id, song.id);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Added to playlist')));
    }
  }
}
