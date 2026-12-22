part of 'studio_page.dart';

// Refresh processing tracks promptly, but sleep until the earliest scheduled
// release when nothing is being transcoded.
Duration? _nextCheck(Iterable<Track> tracks, [DateTime? albumTime]) {
  Duration? delay;
  final now = DateTime.now();
  if (tracks.any((t) => t.pending)) return const Duration(seconds: 6);
  for (final at in [albumTime, ...tracks.map((t) => t.scheduledAt)]) {
    if (at == null) continue;
    final wait = at.difference(now);
    if (wait.isNegative) return const Duration(seconds: 6);
    if (delay == null || wait < delay) delay = wait;
  }
  return delay;
}

String _status(Track t) {
  if (t.scheduledAt != null) return 'Scheduled · ${_stamp(t.scheduledAt!)}';
  if (t.pending) return 'Processing';
  if (t.status == 'failed') return 'Processing failed';
  return t.visibility == 'public' ? 'Published' : 'Private';
}

Widget _tracks(MusicApi api, int revision) => _Feed<List<Track>>(
  'Your tracks',
  api.tracks,
  (ctx, tracks, refresh) => [
    if (tracks.isEmpty)
      const Text('Choose Upload audio to add your first track.', style: _hint),
    for (final t in tracks) _songRow(ctx, api, t, refresh),
  ],
  key: ValueKey(revision),
  poll: _nextCheck,
);

Widget _albumTrackTitle(Track track) => ScrollingTitle(
  track.title,
  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
);

Widget _albumTrackStatus(Track track) => Text(
  _status(track),
  style: _hint.copyWith(fontSize: 11),
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
);

Widget _songRow(
  BuildContext ctx,
  MusicApi api,
  Track t,
  VoidCallback refresh, {
  bool compact = false,
}) => ListTile(
  dense: compact,
  contentPadding: EdgeInsets.zero,
  leading: _coverPreview(api.trackPreviews, t.id, t.cover, compact ? 40 : 48),
  title: compact
      ? _albumTrackTitle(t)
      : Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis),
  subtitle: compact ? _albumTrackStatus(t) : Text(_status(t), style: _hint),
  trailing: t.status == 'ready' && t.visibility == 'private'
      ? _Action.compact(
          'Publish',
          () => _changeVisibility(ctx, api, t, refresh),
        )
      : const Icon(Icons.chevron_right),
  onTap: () => _open(ctx, _track(api, t.id), refresh),
);

Future<void> _changeVisibility(
  BuildContext ctx,
  MusicApi api,
  Track t,
  VoidCallback refresh,
) async {
  final published = t.visibility == 'public';
  if (await _confirm(
    ctx,
    published ? 'Unpublish track?' : 'Publish now?',
    published
        ? 'Listeners will lose access to “${t.title}”.'
        : '“${t.title}” will be available to listeners immediately.'
              '${t.scheduledAt == null ? '' : ' This clears its scheduled release.'}',
    published ? 'Unpublish' : 'Publish',
  )) {
    await api.publish(t.id, !published);
    refresh();
  }
}

Widget _track(
  MusicApi api,
  int id,
) => _Feed<Track>('Track details', () => api.track(id), (ctx, t, refresh) {
  final published = t.visibility == 'public';
  return [
    _hero(
      t.cover,
      t.title,
      _status(t),
      leading: _coverPreview(api.trackPreviews, t.id, t.cover, 84),
    ),
    if (t.description.isNotEmpty) Text(t.description, style: _hint),
    if (t.releaseDate != null)
      Text('Release date · ${t.releaseDate}', style: _hint),
    _gap,
    if (t.pending)
      const Text(
        'Processing audio. This page will refresh automatically.',
        style: _hint,
      ),
    if (t.status == 'failed')
      _Action('Retry processing', Icons.replay, () async {
        await api.retryTrack(id);
        refresh();
      }, primary: true),
    if (t.status == 'ready') ...[
      _Preview(api, t.id),
      _Action(
        published ? 'Unpublish' : 'Publish now',
        published ? Icons.visibility_off_outlined : Icons.public,
        () => _changeVisibility(ctx, api, t, refresh),
        primary: true,
      ),
      if (!published) ..._schedule(ctx, api, id, refresh, at: t.scheduledAt),
    ],
    _gap,
    _Action('Edit track', Icons.edit_outlined, () async {
      final albums = await api.releases();
      if (!ctx.mounted) return;
      await _edit(
        ctx,
        'Edit track',
        {
          'Title': t.title,
          'Description': t.description,
          'Release date': t.releaseDate ?? '',
          'Track number': t.number?.toString() ?? '',
        },
        (v, album) async {
          final number = int.tryParse(v['Track number']!);
          if (album != null &&
              v['Track number']!.isNotEmpty &&
              (number == null || number < 1 || number > 9999)) {
            throw const FormatException('Use a track number from 1 to 9999.');
          }
          await api.updateTrack(id, {
            'title': v['Title'],
            'description': v['Description'],
            if (album != t.albumId) 'album_id': album,
            if (album != null && (album != t.albumId || number != t.number))
              'track_number': number,
            if (v['Release date'] != t.releaseDate &&
                (v['Release date']!.isNotEmpty || t.releaseDate != null))
              'release_date': _optional(v['Release date']!),
          });
        },
        refresh,
        fullScreen: true,
        albums: albums,
        album: t.albumId,
      );
    }),
    ValueListenableBuilder(
      valueListenable: api.trackPreviews.pending,
      builder: (_, pending, _) => _Action(
        'Change track cover',
        Icons.image_outlined,
        () => _pickArt(api, track: id),
        enabled: !pending.containsKey(id),
      ),
    ),
    _Action('Upload lyrics', Icons.upload_file_outlined, () async {
      // Some file pickers have no MIME mapping for LRC. Check the name here.
      final file = await FilePicker.pickFile(
        dialogTitle: 'Choose TXT, LRC, SRT, VTT or TTML lyrics',
      );
      if (file == null || !ctx.mounted) return;
      final format = file.name.split('.').last.toLowerCase();
      if (!file.name.contains('.') ||
          !const {'txt', 'lrc', 'srt', 'vtt', 'ttml'}.contains(format)) {
        throw const FormatException(
          'Choose a TXT, LRC, SRT, VTT or TTML file.',
        );
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in file.readAsByteStream()) {
        if (bytes.length + chunk.length > 128 * 1024) {
          throw const FormatException('Choose a lyrics file up to 128 KiB.');
        }
        bytes.add(chunk);
      }
      final String source;
      try {
        source = utf8.decode(bytes.takeBytes());
      } on FormatException {
        throw const FormatException(
          'Save your lyrics file as UTF-8 and try again.',
        );
      }
      if (source.trim().isEmpty || source.contains('\x00')) {
        throw const FormatException('Choose a non-empty UTF-8 lyrics file.');
      }
      if (!ctx.mounted) return;
      await api.saveLyrics(id, source, format: format);
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(const SnackBar(content: Text('Lyrics uploaded.')));
      }
    }),
    const Text(
      'TXT, LRC, SRT, VTT or TTML up to 128 KiB. Uploading replaces existing lyrics.',
      style: _hint,
    ),
    _Action('Delete track', Icons.delete_outline, () async {
      if (await _confirm(
        ctx,
        'Delete track?',
        'Permanently remove “${t.title}” from your catalog and cancel its schedule?',
        'Delete',
      )) {
        await api.removeTrack(t);
        if (ctx.mounted) Navigator.pop(ctx);
      }
    }, danger: true),
  ];
}, poll: (t) => _nextCheck([t]));

Widget _hero(String? url, String title, String subtitle, {Widget? leading}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          leading ?? _Art(url, size: 84),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _subhead),
                const SizedBox(height: 4),
                Text(subtitle, style: _hint),
              ],
            ),
          ),
        ],
      ),
    );

Widget _profile(MusicApi api) => _Feed<StudioProfile>(
  'Artist profile',
  api.profile,
  (ctx, a, refresh) => [
    _hero(
      a.image,
      a.name,
      '@${a.username}',
      leading: ArtistPhoto(api, size: 84, viewable: true),
    ),
    Text(
      a.bio.isEmpty ? 'Add a bio to introduce your music.' : a.bio,
      style: _hint,
    ),
    _gap,
    _Action(
      'Edit profile',
      Icons.edit_outlined,
      () => _edit(
        ctx,
        'Edit profile',
        {'Artist name': a.name, 'Username': a.username, 'Bio': a.bio},
        (v, _) =>
            api.updateProfile(v['Artist name']!, v['Username']!, v['Bio']!),
        refresh,
      ),
      primary: true,
    ),
    ValueListenableBuilder(
      valueListenable: api.pendingArtistPhoto,
      builder: (_, pending, _) => _Action(
        'Change artist photo',
        Icons.add_a_photo_outlined,
        () => _pickArt(api),
        enabled: pending == null,
      ),
    ),
    _gap,
    const Text(
      'Artwork is public. Choose a JPEG or PNG up to 5 MiB and 8 megapixels.',
      style: _hint,
    ),
  ],
  showRefresh: false,
);

Widget _albums(MusicApi api) => _Feed<List<Release>>(
  'Releases',
  api.releases,
  (ctx, list, refresh) => [
    _Action(
      'Create album',
      Icons.add,
      () => _albumForm(ctx, api, refresh),
      primary: true,
    ),
    _gap,
    const Text('Albums', style: _subhead),
    if (list.isEmpty)
      const Text(
        'Create an album, then add tracks from your catalog.',
        style: _hint,
      ),
    for (final a in list)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _albumCover(api, a, 48),
        title: Text(a.title),
        subtitle: Text(a.date ?? 'No release date', style: _hint),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(ctx, _album(api, a.id), refresh),
      ),
    _gap,
    const Text(
      'To schedule a single, open it under Music → Tracks.',
      style: _hint,
    ),
  ],
);

Future<void> _albumForm(
  BuildContext ctx,
  MusicApi api,
  VoidCallback refresh, [
  Release? a,
]) => _edit(
  ctx,
  a == null ? 'Create album' : 'Edit album',
  {'Title': a?.title ?? '', 'Release date': a?.date ?? ''},
  (v, _) => api.saveAlbum(a?.id, v['Title']!, _optional(v['Release date']!)),
  refresh,
);

Widget _albumCover(MusicApi api, Release album, double size) => _coverPreview(
  api.albumPreviews,
  album.id,
  album.cover,
  size,
  placeholder: Image.asset(
    'assets/images/home/vinyl.jpg',
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  ),
);

Widget _coverPreview(
  CoverPreviews covers,
  int id,
  String? url,
  double size, {
  Widget? placeholder,
}) => ValueListenableBuilder(
  valueListenable: covers,
  builder: (_, previews, _) {
    final preview = previews[id];
    return ValueListenableBuilder(
      valueListenable: covers.pending,
      builder: (_, pending, _) => _Art(
        preview?.url ?? url,
        size: size,
        bytes: pending[id] ?? preview?.bytes,
        placeholder: placeholder,
      ),
    );
  },
);

Future<List<Track>?> _pickAlbumTracks(BuildContext context, List<Track> songs) {
  final selected = <int, Track>{};
  return showModalBottomSheet<List<Track>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => StatefulBuilder(
      builder: (context, update) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(child: Text('Add tracks', style: _subhead)),
                    TextButton(
                      onPressed: () => update(() {
                        if (selected.length == songs.length) {
                          selected.clear();
                        } else {
                          for (final song in songs) {
                            selected[song.id] = song;
                          }
                        }
                      }),
                      child: Text(
                        selected.length == songs.length
                            ? 'Clear all'
                            : 'Select all',
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: songs.length,
                  separatorBuilder: (_, _) => const Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: _line,
                  ),
                  itemBuilder: (_, i) {
                    final song = songs[i];
                    return CheckboxListTile(
                      dense: true,
                      title: _albumTrackTitle(song),
                      subtitle: _albumTrackStatus(song),
                      value: selected.containsKey(song.id),
                      onChanged: (checked) => update(() {
                        if (checked == true) {
                          selected[song.id] = song;
                        } else {
                          selected.remove(song.id);
                        }
                      }),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(sheet),
                      child: const Text('Cancel'),
                    ),
                    const Spacer(),
                    FilledButton(
                      style: _actionStyle,
                      onPressed: selected.isEmpty
                          ? null
                          : () =>
                                Navigator.pop(sheet, selected.values.toList()),
                      child: Text('Add (${selected.length})'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _album(MusicApi api, int id) => _Feed<Release>(
  'Album details',
  () => api.release(id),
  (ctx, a, refresh) {
    final private = a.tracks.where((t) => t.visibility == 'private').toList();
    final scheduled = private.where((t) => t.scheduledAt != null).length;
    final published = a.tracks.length - private.length;
    final ready = private.every((t) => t.status == 'ready');
    final scheduleActions = _schedule(
      ctx,
      api,
      id,
      refresh,
      album: true,
      at: a.scheduledAt,
      pending: scheduled > 0,
      ready: a.tracks.isNotEmpty && ready,
    );
    return [
      _hero(
        a.cover,
        a.title,
        a.date ?? 'No release date',
        leading: _albumCover(api, a, 84),
      ),
      _gap,
      const Text('Release status', style: _subhead),
      if (a.published)
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.check_circle, color: Color(0xff207443)),
          title: Text('Published'),
        )
      else
        Text(
          a.scheduledAt == null
              ? 'Draft'
              : 'Scheduled · ${_stamp(a.scheduledAt!)}',
          style: _subhead,
        ),
      if (!a.published || private.isNotEmpty || a.scheduledAt != null) ...[
        if (a.tracks.isEmpty)
          const Text('Add a track to release this album.', style: _hint)
        else ...[
          Text(
            '$published of ${a.tracks.length} tracks published',
            style: _hint,
          ),
        ],
        if (!ready)
          const Text(
            'All private tracks must be ready before you can release or schedule the album.',
            style: _hint,
          ),
        _Action(
          a.published ? 'Release remaining tracks' : 'Release album',
          Icons.public,
          () async {
            final count = private.length;
            if (!await _confirm(
              ctx,
              'Release album now?',
              count == 0
                  ? '“${a.title}” will be visible to listeners immediately. Published singles stay public.'
                  : 'Listeners will immediately be able to hear ${count == 1 ? "1 private track" : "$count private tracks"} on “${a.title}”.'
                        '${scheduled > 0 ? " This clears their release schedules." : ""}'
                        '${published > 0 ? " Published tracks stay unchanged." : ""}',
              'Release now',
            )) {
              return;
            }
            await api.publishAlbum(id, [for (final t in private) t.id]);
            if (ctx.mounted) refresh();
          },
          enabled: a.tracks.isNotEmpty && ready,
          primary: true,
        ),
        if (a.scheduledAt != null || scheduled > 0)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Manage schedule'),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: scheduleActions,
          )
        else
          ...scheduleActions,
      ],
      _gap,
      _Action(
        'Edit album',
        Icons.edit_outlined,
        () => _albumForm(ctx, api, refresh, a),
      ),
      ValueListenableBuilder(
        valueListenable: api.albumPreviews.pending,
        builder: (_, pending, _) => _Action(
          'Change album cover',
          Icons.image_outlined,
          () => _pickArt(api, album: id),
          enabled: !pending.containsKey(id),
        ),
      ),
      _Action('Delete album', Icons.delete_outline, () async {
        if (await _confirm(
          ctx,
          'Delete album?',
          'Tracks become singles and keep their visibility. Pending schedules will be cleared.',
          'Delete',
        )) {
          await api.removeAlbum(id);
          if (ctx.mounted) Navigator.pop(ctx);
        }
      }, danger: true),
      _gap,
      Text('Tracks · ${a.tracks.length}', style: _subhead),
      for (final (index, track) in a.tracks.indexed) ...[
        if (index > 0) const Divider(height: 1, color: _line),
        _songRow(ctx, api, track, refresh, compact: true),
      ],
      _Action('Add tracks', Icons.add, () async {
        final songs = (await api.tracks())
            .where((t) => t.albumId == null)
            .toList();
        if (!ctx.mounted) return;
        if (songs.isEmpty) {
          throw const FormatException(
            'No singles available. Upload audio or move a track using Edit track.',
          );
        }
        final selected = await _pickAlbumTracks(ctx, songs);
        if (selected == null || selected.isEmpty || !ctx.mounted) return;
        final scheduledCount = selected
            .where((t) => t.scheduledAt != null)
            .length;
        if (scheduledCount > 0 &&
            !await _confirm(
              ctx,
              'Move scheduled tracks?',
              scheduledCount == 1
                  ? 'Adding these tracks cancels one release schedule.'
                  : 'Adding these tracks cancels $scheduledCount release schedules.',
              'Move',
            )) {
          return;
        }
        var lastNumber = a.tracks.length;
        for (final track in a.tracks) {
          lastNumber = math.max(lastNumber, track.number ?? 0);
        }
        if (lastNumber + selected.length > 9999) {
          throw const FormatException(
            'Reorder the album or select fewer tracks. Track numbers cannot exceed 9999.',
          );
        }
        var added = 0;
        try {
          for (final track in selected) {
            await api.updateTrack(track.id, {
              'album_id': id,
              'track_number': lastNumber + added + 1,
            });
            added++;
          }
        } catch (error) {
          throw FormatException(
            'Added $added of ${selected.length} tracks. ${_message(error)}',
          );
        } finally {
          if (ctx.mounted) refresh();
        }
      }),
      if (a.tracks.length > 1)
        _Action('Reorder tracks', Icons.swap_vert, () async {
          final ordered = [...a.tracks];
          final save = await showDialog<bool>(
            context: ctx,
            builder: (c) => StatefulBuilder(
              builder: (c, update) => AlertDialog(
                title: const Text('Reorder tracks'),
                content: SizedBox(
                  width: 400,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: ordered.length,
                    itemBuilder: (_, i) => Row(
                      children: [
                        Expanded(child: Text('${i + 1}. ${ordered[i].title}')),
                        for (final d in [-1, 1])
                          IconButton(
                            tooltip: d < 0 ? 'Move up' : 'Move down',
                            icon: Icon(
                              d < 0 ? Icons.arrow_upward : Icons.arrow_downward,
                            ),
                            onPressed: i + d < 0 || i + d >= ordered.length
                                ? null
                                : () => update(
                                    () => ordered.insert(
                                      i + d,
                                      ordered.removeAt(i),
                                    ),
                                  ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Save order'),
                  ),
                ],
              ),
            ),
          );
          if (save == true) {
            await api.reorder(id, ordered.map((t) => t.id).toList());
            refresh();
          }
        }),
    ];
  },
  showRefresh: false,
  poll: (a) => _nextCheck(a.tracks, a.scheduledAt),
);

List<Widget> _schedule(
  BuildContext ctx,
  MusicApi api,
  int id,
  VoidCallback refresh, {
  bool album = false,
  DateTime? at,
  bool pending = false,
  bool ready = true,
}) => [
  if (ready)
    _Action(
      at == null && !pending ? 'Schedule release' : 'Reschedule release',
      Icons.schedule,
      () async {
        final now = DateTime.now();
        final initial = at != null && at.isAfter(now)
            ? at
            : now.add(const Duration(hours: 1));
        final date = await showDatePicker(
          context: ctx,
          initialDate: initial,
          firstDate: now,
          lastDate: DateTime(9999, 12, 31),
        );
        if (date == null || !ctx.mounted) return;
        final time = await showTimePicker(
          context: ctx,
          initialTime: TimeOfDay.fromDateTime(initial),
        );
        if (time == null || !ctx.mounted) return;
        final local = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        );
        if (!local.isAfter(DateTime.now())) {
          throw const FormatException('Choose a future release time.');
        }
        if (await _confirm(
          ctx,
          'Schedule release?',
          '${_stamp(local)} · local time (${local.timeZoneName})\n\n${album ? "The album will go live at this time. This replaces schedules for all current private tracks. Published singles stay public." : "This track will go public automatically."}',
          'Schedule',
        )) {
          await api.schedule(id, local, album: album);
          refresh();
        }
      },
    ),
  if (at != null || pending)
    _Action('Cancel schedule', Icons.event_busy, () async {
      if (await _confirm(
        ctx,
        'Cancel schedule?',
        album
            ? 'Clear all pending schedules on this album?'
            : 'The track will stay private.',
        'Clear schedule',
      )) {
        await api.schedule(id, null, album: album);
        refresh();
      }
    }),
];

String? _optional(String v) => v.isEmpty ? null : v;

class _ReleaseDateField extends StatelessWidget {
  const _ReleaseDateField(this.value, this.onChanged);

  final String value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = DateTime.tryParse(value);
    final enabled = onChanged != null;
    return InkWell(
      key: const ValueKey('Release date'),
      onTap: !enabled
          ? null
          : () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: selected ?? DateTime.now(),
                firstDate: DateTime(math.min(1900, selected?.year ?? 1900)),
                lastDate: DateTime(
                  math.max(2100, selected?.year ?? 2100),
                  12,
                  31,
                ),
                initialEntryMode: DatePickerEntryMode.calendarOnly,
              );
              if (context.mounted && picked != null) onChanged!(_date(picked));
            },
      child: InputDecorator(
        decoration: InputDecoration(
          enabled: enabled,
          labelText: 'Release date',
          helperText: 'For display only. Schedule publication separately.',
          helperMaxLines: 2,
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: value.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear release date',
                  onPressed: enabled ? () => onChanged!('') : null,
                  icon: const Icon(Icons.clear),
                ),
        ),
        child: Text(value.isEmpty ? 'Optional' : value),
      ),
    );
  }
}

Future<int?> _chooseTrackAlbum(
  BuildContext context,
  List<Release> albums,
  int? current,
) {
  FocusScope.of(context).unfocus();
  // Zero means Single. Dismissing the sheet returns null and keeps the selection.
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheet).height * .65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
              child: Row(
                children: [
                  const Expanded(child: Text('Choose album', style: _subhead)),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(sheet),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                itemCount: albums.length + 1,
                itemBuilder: (_, index) {
                  final item = index == 0 ? null : albums[index - 1];
                  final selected = current == item?.id;
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    selected: selected,
                    selectedTileColor: Theme.of(sheet).colorScheme.onSurface
                        .withValues(alpha: .06),
                    leading: Icon(
                      item == null
                          ? Icons.music_note_outlined
                          : Icons.album_outlined,
                    ),
                    title: Text(
                      item?.title ?? 'Single',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: item == null ? const Text('No album') : null,
                    trailing: selected ? const Icon(Icons.check_circle) : null,
                    onTap: () => Navigator.pop(sheet, item?.id ?? 0),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _edit(
  BuildContext context,
  String title,
  Map<String, String> values,
  Future<void> Function(Map<String, String>, int?) save,
  VoidCallback refresh, {
  bool fullScreen = false,
  List<Release>? albums,
  int? album,
}) async {
  bool busy = false;
  String? error;
  final original = album;
  Widget editor(BuildContext context) => StatefulBuilder(
    builder: (ctx, update) {
      final fields = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final key in values.keys) ...[
            if (key == 'Track number' && albums != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Semantics(
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: busy
                        ? null
                        : () async {
                            final id = await _chooseTrackAlbum(
                              ctx,
                              albums,
                              album,
                            );
                            if (id == null || !ctx.mounted) return;
                            update(() {
                              album = id == 0 ? null : id;
                              error = null;
                            });
                          },
                    child: InputDecorator(
                      decoration: InputDecoration(
                        enabled: !busy,
                        labelText: 'Album',
                        prefixIcon: Icon(
                          album == null
                              ? Icons.music_note_outlined
                              : Icons.album_outlined,
                        ),
                        suffixIcon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                        ),
                      ),
                      child: Text(
                        album == null
                            ? 'Single'
                            : albums
                                      .where((a) => a.id == album)
                                      .firstOrNull
                                      ?.title ??
                                  'Unavailable album',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            if (key == 'Release date')
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _ReleaseDateField(
                  values[key]!,
                  busy
                      ? null
                      : (date) => update(() {
                          values[key] = date;
                          error = null;
                        }),
                ),
              )
            else if (key != 'Track number' || album != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: TextFormField(
                  key: ValueKey(key),
                  initialValue: values[key],
                  enabled: !busy,
                  keyboardType: key == 'Track number'
                      ? TextInputType.number
                      : TextInputType.text,
                  maxLines: key == 'Bio' || key == 'Description' ? 4 : 1,
                  textAlignVertical: key == 'Description'
                      ? TextAlignVertical.top
                      : null,
                  decoration: InputDecoration(
                    labelText: key,
                    alignLabelWithHint: key == 'Description',
                    floatingLabelBehavior: key == 'Description'
                        ? FloatingLabelBehavior.always
                        : null,
                    hintText: key == 'Description'
                        ? 'Add a description (optional)'
                        : null,
                  ),
                  onChanged: (v) => values[key] = v.trim(),
                ),
              ),
          ],
          if (album != original)
            const _Notice('Changing albums clears the track’s schedule.'),
          if (error != null) _Notice(error!, isError: true),
        ],
      );
      final saveButton = FilledButton(
        onPressed: busy
            ? null
            : () async {
                update(() {
                  busy = true;
                  error = null;
                });
                try {
                  await save(values, album);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    update(() {
                      error = _message(e);
                      busy = false;
                    });
                  }
                }
              },
        child: const Text('Save'),
      );
      return PopScope(
        canPop: !busy,
        child: fullScreen
            ? Scaffold(
                appBar: AppBar(
                  title: Text(title),
                  actions: [
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: saveButton,
                    ),
                  ],
                ),
                body: SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: fields,
                      ),
                    ),
                  ),
                ),
              )
            : AlertDialog(
                title: Text(title),
                scrollable: true,
                content: SizedBox(width: 400, child: fields),
                actions: [
                  TextButton(
                    onPressed: busy ? null : () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  saveButton,
                ],
              ),
      );
    },
  );
  final theme = Theme.of(context);
  final changed = fullScreen
      ? await Navigator.push<bool>(
          context,
          MaterialPageRoute<bool>(
            builder: (ctx) => Theme(data: theme, child: editor(ctx)),
          ),
        )
      : await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: editor,
        );
  if (changed == true) refresh();
}

class _Preview extends StatefulWidget {
  const _Preview(this.api, this.id);
  final MusicApi api;
  final int id;
  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  AudioPlayer? player;
  bool active = false;
  @override
  void dispose() {
    unawaited(player?.dispose());
    super.dispose();
  }

  Future<void> toggle() async {
    if (active) {
      await player?.stop();
      if (mounted) setState(() => active = false);
      return;
    }
    final audio = player ??= createMusicPlayer();
    widget.api.pauseListener?.call();
    await widget.api.loadStream(
      widget.id,
      (url) => audio.setUrl(url),
      () => mounted,
    );
    if (!mounted) return;
    setState(() => active = true);
    unawaited(play(audio));
  }

  Future<void> play(AudioPlayer audio) async {
    try {
      await audio.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Preview failed. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => active = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Action(
    active ? 'Stop preview' : 'Preview audio',
    active ? Icons.stop : Icons.play_arrow,
    toggle,
  );
}
