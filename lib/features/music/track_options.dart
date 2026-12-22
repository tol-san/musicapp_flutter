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
          await _choosePlaylist(context, api, song);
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
}

Future<void> _choosePlaylist(
  BuildContext context,
  MusicApi api,
  Track song,
) async {
  final playlists = await api.personalPlaylists();
  if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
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
  if (!context.mounted || selected == null) return;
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
    if (result == null || !context.mounted) return;
    id = await api.createPlaylist(result);
  }
  await api.addPlaylistTrack(id, song.id);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Added to playlist')));
  }
}

typedef _PlayerOption = FutureOr<void> Function();

Future<void> _showPlayerOptions(
  BuildContext context,
  _PlayerFront front,
) async {
  final player = front.player;
  final index = player.index;
  final (art, title, artist) = player.track;
  final api = player.api;
  final song = api == null ? null : player.tracks[index];
  final album = song?.album;
  final credits = song?.credits ?? const <ArtistCredit>[];
  final lead =
      credits.where((c) => c.role == 'Main Artist').firstOrNull ??
      credits.firstOrNull;
  final liked = player.liked;
  final action = await _songSheet<_PlayerOption>(context, (ctx) {
    Widget option(
      IconData icon,
      String label,
      _PlayerOption run, {
      Color? color,
    }) => ListTile(
      leading: Icon(icon, color: color),
      title: Text(label),
      onTap: () => Navigator.pop(ctx, run),
    );
    return [
      ListTile(
        leading: _Art(art, 50),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: _bold, fontSize: 16),
        ),
        subtitle: Text(
          [
            artist,
            if (album != null) album.title,
          ].where((s) => s.isNotEmpty).join(' • '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ),
      const Divider(color: Colors.white12, height: 20),
      option(Icons.share_outlined, 'Share', () => _shareSong(context, player)),
      if (front.lyrics != null)
        option(
          Icons.lyrics_outlined,
          'View lyrics',
          front.showLyrics,
          color: _queueAccent,
        ),
      option(
        liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        liked ? 'Remove from Liked Songs' : 'Add to Liked Songs',
        player.toggleLike,
        color: liked ? _musicAccent : null,
      ),
      if (api != null && song != null)
        option(
          Icons.add_circle_outline_rounded,
          'Add to playlist',
          () => _choosePlaylist(context, api, song),
        ),
      option(
        Icons.queue_music_rounded,
        'Go to Queue',
        () => _showQueue(context, player),
      ),
      if (album != null)
        option(
          Icons.album_outlined,
          'Go to album',
          () => _showCollection(
            context,
            player,
            player.librarySession,
            album: album,
          ),
        ),
      if (api != null && lead != null)
        option(Icons.person_outline_rounded, 'Go to artist', () async {
          final info =
              await api.artistProfile(lead.id) ?? const ArtistProfile();
          if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
            return;
          }
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => Theme(
                data: _musicTheme,
                child: _ArtistDetails(
                  player,
                  lead,
                  info,
                  _artistImageUrl(info, lead),
                  fromPlayer: true,
                ),
              ),
            ),
          );
        }),
      option(
        Icons.tune_rounded,
        'Mix · Crossfade',
        () => _queueOptions(context, player, true),
      ),
      option(
        Icons.timer_outlined,
        'Sleep timer',
        () => _queueOptions(context, player, false),
      ),
      option(
        front.vinyl ? Icons.crop_square_rounded : Icons.album_outlined,
        front.vinyl ? 'Show square artwork' : 'Vinyl mode',
        front.toggleCover,
      ),
      option(Icons.copy_rounded, 'Copy song details', () async {
        await Clipboard.setData(ClipboardData(text: '$title — $artist'));
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Song details copied')));
        }
      }),
    ];
  });
  if (!context.mounted || action == null) return;
  if (index != player.index) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Song changed. Open options again.')),
    );
    return;
  }
  try {
    await action();
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(apiError(error))));
    }
  }
}
