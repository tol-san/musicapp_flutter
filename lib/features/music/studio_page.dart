import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/network/dio_client.dart';
import '../auth/state/auth_controller.dart';
import 'music_api.dart';

const purple = Color(0xff57058e);
const heading = TextStyle(fontSize: 20, fontWeight: FontWeight.w600);

class StudioPage extends ConsumerStatefulWidget {
  const StudioPage({super.key});
  @override
  ConsumerState<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends ConsumerState<StudioPage> {
  final name = TextEditingController(),
      handle = TextEditingController(),
      title = TextEditingController();
  String? artist, loadError, error, stage, ticketId;
  List<Track> tracks = [];
  bool loading = true, rights = false;
  Timer? poll;
  PlatformFile? file;
  int size = 0;
  double? progress;
  MusicApi get api => ref.read(musicProvider);

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    poll?.cancel();
    name.dispose();
    handle.dispose();
    title.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    poll?.cancel();
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      artist ??= await api.artist();
      if (!mounted) return;
      if (artist != null) tracks = await api.tracks();
      if (mounted && tracks.any((t) => t.pending)) {
        poll = Timer(const Duration(seconds: 5), refresh);
      }
    } catch (e) {
      loadError = apiError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> run(String label, Future<void> Function() action) async {
    setState(() {
      stage = label;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      error = e is FormatException ? e.message : apiError(e);
    } finally {
      if (mounted) {
        setState(() {
          stage = null;
          progress = null;
        });
      }
    }
  }

  Future<void> create() => run('Creating profile…', () async {
    final username = handle.text.trim().toLowerCase();
    if (name.text.trim().isEmpty ||
        utf8.encode(name.text.trim()).length > 120 ||
        !RegExp(r'^[a-z0-9_]{3,32}$').hasMatch(username)) {
      throw const FormatException(
        'Enter a short artist name and a valid username.',
      );
    }
    await api.createArtist(name.text.trim(), username);
    if (mounted) await refresh();
  });

  Future<void> pick() => run('Choosing audio…', () async {
    final selected = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: formats.keys.toList(),
    );
    if (selected == null || !mounted) return;
    final bytes = await selected.length();
    if (!mounted) return;
    if (!formats.containsKey(selected.extension?.toLowerCase()) ||
        bytes == null ||
        bytes <= 0 ||
        bytes > 200 * 1024 * 1024) {
      throw const FormatException(
        'Choose a supported, nonempty file up to 200 MiB.',
      );
    }
    file = selected;
    size = bytes;
    rights = false;
    title.text = selected.name.substring(0, selected.name.lastIndexOf('.'));
  });

  Future<void> upload() => run('Preparing upload…', () async {
    final song = title.text.trim();
    if (song.isEmpty || utf8.encode(song).length > 200) {
      throw const FormatException('Enter a title up to 200 UTF-8 bytes.');
    }
    if (!rights || file == null) return;
    if (ticketId == null) {
      final ticket = await api.ticket(
        formats[file!.extension!.toLowerCase()]!,
        size,
      );
      if (!mounted) return;
      setState(() => stage = 'Uploading…');
      try {
        await api.put(ticket, file!, size, (sent, total) {
          if (mounted) setState(() => progress = sent / size);
        });
      } catch (_) {
        if (!mounted) return;
        // A lost PUT response may still mean the object exists.
        ticketId = ticket['upload_id'];
        throw const FormatException(
          'Storage did not confirm the upload. Retry registration first, or start over if the file is missing.',
        );
      }
      ticketId = ticket['upload_id'];
    }
    if (!mounted) return;
    setState(() {
      stage = 'Saving track…';
      progress = null;
    });
    await api.register(ticketId!, song);
    if (!mounted) return;
    reset();
    await refresh();
  });

  void reset() {
    ticketId = null;
    file = null;
    rights = false;
    title.clear();
    error = null;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(musicProvider);
    final user = ref.watch(authControllerProvider).value;
    final busy = stage != null;
    final locked = busy || ticketId != null;
    return Theme(
      data: ThemeData(
        colorSchemeSeed: purple,
        fontFamily: 'Poppins',
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xfffaf8fc),
        appBar: AppBar(
          title: Text('Hello ${user?.displayName ?? user?.email}'),
          actions: [
            IconButton(
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout),
              onPressed: busy
                  ? null
                  : () => ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const Text(
                    'Music studio',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
                  ),
                  if (loading && artist == null)
                    const LinearProgressIndicator()
                  else if (artist != null || loadError == null)
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      margin: const EdgeInsets.symmetric(vertical: 16),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 14,
                          children: [
                            if (artist == null) ...[
                              const Text(
                                'Create your artist profile',
                                style: heading,
                              ),
                              const Text(
                                'Use a verified account. You only need to do this once.',
                              ),
                              TextField(
                                controller: name,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Artist name',
                                ),
                              ),
                              TextField(
                                controller: handle,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Username',
                                  prefixText: '@',
                                  helperText:
                                      '3–32 letters, numbers or underscores',
                                  helperMaxLines: 2,
                                ),
                              ),
                              FilledButton(
                                onPressed: busy ? null : create,
                                child: const Text('Create profile'),
                              ),
                            ] else ...[
                              Text('Upload as $artist', style: heading),
                              const Text(
                                'MP3, WAV, FLAC, M4A, AAC or Ogg\nUp to 200 MiB and 15 minutes',
                              ),
                              OutlinedButton.icon(
                                onPressed: locked ? null : pick,
                                icon: const Icon(Icons.audio_file_outlined),
                                label: Text(
                                  file == null
                                      ? 'Choose audio'
                                      : 'Change audio',
                                ),
                              ),
                              if (file != null) ...[
                                Text(
                                  '${file!.name} · ${(size / 1048576).toStringAsFixed(2)} MiB',
                                ),
                                TextField(
                                  controller: title,
                                  enabled: !locked,
                                  decoration: const InputDecoration(
                                    labelText: 'Track title',
                                  ),
                                ),
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: rights,
                                  onChanged: locked
                                      ? null
                                      : (v) => setState(() => rights = v!),
                                  title: const Text(
                                    'I have the rights to upload this audio.',
                                  ),
                                ),
                                FilledButton.icon(
                                  onPressed: busy || !rights ? null : upload,
                                  icon: const Icon(Icons.lock_outline),
                                  label: Text(
                                    ticketId == null
                                        ? 'Upload privately'
                                        : 'Retry registration',
                                  ),
                                ),
                                if (ticketId != null && !busy)
                                  TextButton(
                                    onPressed: () => setState(reset),
                                    child: const Text('Start over'),
                                  ),
                              ],
                            ],
                            if (busy) ...[
                              LinearProgressIndicator(value: progress),
                              Text(stage!),
                            ],
                            if (error != null)
                              Text(
                                error!,
                                style: const TextStyle(color: Colors.red),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (artist != null) ...[
                    Row(
                      children: [
                        const Expanded(
                          child: Text('My tracks', style: heading),
                        ),
                        IconButton(
                          tooltip: 'Refresh tracks',
                          onPressed: loading || busy ? null : refresh,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                    if (tracks.isEmpty && !loading && loadError == null)
                      const Text(
                        'Your private preview will appear here after upload.',
                      ),
                    for (final track in tracks)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(track.title),
                        subtitle: Text(
                          '${track.visibility} · ${track.pending ? "processing" : track.status}${track.seconds == null ? "" : " · ${track.seconds}s"}',
                        ),
                        trailing: track.status == 'ready'
                            ? IconButton.filled(
                                tooltip: 'Stream track',
                                icon: const Icon(Icons.play_arrow),
                                onPressed: () => showModalBottomSheet(
                                  context: context,
                                  useSafeArea: true,
                                  builder: (_) => _Player(track, api),
                                ),
                              )
                            : Icon(
                                track.pending
                                    ? Icons.schedule
                                    : Icons.error_outline,
                              ),
                      ),
                  ],
                  if (loadError != null) ...[
                    Text(loadError!),
                    TextButton(onPressed: refresh, child: const Text('Retry')),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Player extends StatefulWidget {
  const _Player(this.track, this.api);
  final Track track;
  final MusicApi api;
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  final player = createMusicPlayer();
  late final StreamSubscription<PlayerException> errors;
  String? error;
  @override
  void initState() {
    super.initState();
    errors = player.errorStream.listen((_) => failed());
    start();
  }

  void failed() {
    if (mounted) {
      setState(
        () => error = 'Playback failed. Check the media server and retry.',
      );
    }
  }

  Future<void> start() async {
    setState(() => error = null);
    try {
      await widget.api.loadStream(
        widget.track.id,
        player.setUrl,
        () => mounted,
      );
      if (mounted) await player.play();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = apiError(e) == 'Something went wrong'
              ? 'Cannot play this stream. Try again.'
              : apiError(e),
        );
      }
    }
  }

  @override
  void dispose() {
    errors.cancel();
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const Text('HLS stream'),
          Text(
            widget.track.title,
            style: heading,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (error != null) ...[
            Text(error!),
            TextButton(onPressed: start, child: const Text('Retry playback')),
          ] else
            StreamBuilder(
              stream: player.playerStateStream,
              builder: (_, snapshot) {
                final state = snapshot.data;
                if (state == null ||
                    [
                      ProcessingState.idle,
                      ProcessingState.loading,
                      ProcessingState.buffering,
                    ].contains(state.processingState)) {
                  return const LinearProgressIndicator();
                }
                final done = state.processingState == ProcessingState.completed;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filled(
                      icon: Icon(
                        done
                            ? Icons.replay
                            : state.playing
                            ? Icons.pause
                            : Icons.play_arrow,
                      ),
                      onPressed: done
                          ? start
                          : state.playing
                          ? player.pause
                          : player.play,
                    ),
                    StreamBuilder(
                      stream: player.positionStream,
                      builder: (_, s) => Text('  ${s.data?.inSeconds ?? 0} s'),
                    ),
                  ],
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    ),
  );
}
