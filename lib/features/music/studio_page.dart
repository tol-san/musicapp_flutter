import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/dio_client.dart';
import '../auth/state/auth_controller.dart';
import 'artist_photo.dart';
import 'music_api.dart';
import 'player_title.dart';

part 'upload_widgets.dart';
part 'studio_common.dart';
part 'studio_reports.dart';
part 'studio_catalog.dart';

class StudioPage extends ConsumerStatefulWidget {
  const StudioPage({super.key});
  @override
  ConsumerState<StudioPage> createState() => _StudioPageState();
}

class _StudioPageState extends ConsumerState<StudioPage> {
  final name = TextEditingController(),
      handle = TextEditingController(),
      title = TextEditingController();
  int tab = 1, days = 30;
  bool showTracks = false;
  bool retryingRegistration = false;
  int revision = 0;
  CancelToken? transfer;
  String? artist, loadError, error, stage, ticketId;
  bool loading = true;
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
    name.dispose();
    handle.dispose();
    transfer?.cancel();
    title.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      artist = await api.artist();
    } catch (e) {
      if (mounted) loadError = apiError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> run(String label, Future<void> Function() action) async {
    if (stage != null) return;
    setState(() {
      retryingRegistration = ticketId != null;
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
    title.text = selected.name.substring(0, selected.name.lastIndexOf('.'));
  });

  Future<void> upload() async {
    FocusScope.of(context).unfocus();
    final song = title.text.trim();
    if (song.isEmpty || utf8.encode(song).length > 200) {
      setState(() => error = 'Enter a title up to 200 UTF-8 bytes.');
      return;
    }
    if (file == null) return;
    await sendTrack(song);
  }

  Future<void> sendTrack(String song) => run('Preparing upload…', () async {
    if (ticketId == null) {
      final client = api;
      final ticket = await client.ticket(
        formats[file!.extension!.toLowerCase()]!,
        size,
      );
      final uploadId = ticket['upload_id'] as String;
      if (!mounted) {
        await client.cancelUpload(uploadId);
        return;
      }
      final token = CancelToken();
      setState(() {
        stage = 'Uploading…';
        transfer = token;
        progress = 0;
      });
      try {
        await client.put(ticket, file!, size, (sent, total) {
          if (mounted && transfer == token && !token.isCancelled) {
            final fraction = (sent / size).clamp(0.0, 1.0).toDouble();
            if ((fraction * 100).floor() != ((progress ?? 0) * 100).floor()) {
              setState(() => progress = fraction);
            }
          }
        }, cancelToken: token);
        if (!mounted || token.isCancelled) return;
      } catch (_) {
        if (!mounted || token.isCancelled) return;
        // A lost PUT response may still mean the object exists.
        ticketId = uploadId;
        throw const FormatException(
          'Storage did not confirm the upload. Retry registration first, or start over if the file is missing.',
        );
      } finally {
        transfer = null;
        if (token.isCancelled) {
          if (mounted) setState(() => stage = 'Cancelling upload…');
          try {
            await client.cancelUpload(uploadId);
          } catch (_) {
            throw const FormatException(
              'Transfer stopped. The server could not confirm cancellation. The unused ticket will expire automatically.',
            );
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Upload cancelled. Your track details are still here.',
                ),
              ),
            );
          }
        }
      }
      ticketId = uploadId;
    }
    if (!mounted) return;
    setState(() {
      stage = 'Saving track…';
      progress = null;
    });
    await api.register(ticketId!, song);
    if (!mounted) return;
    setState(() {
      reset();
      revision++;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('“$song” uploaded privately.'),
        action: SnackBarAction(
          label: 'View tracks',
          onPressed: () {
            if (mounted) {
              setState(() {
                tab = 1;
                showTracks = true;
              });
            }
          },
        ),
      ),
    );
  });

  Future<void> startOver() => run('Closing upload…', () async {
    await api.cancelUpload(ticketId!);
    if (!mounted) return;
    reset();
  });

  void reset() {
    ticketId = null;
    file = null;
    title.clear();
    error = null;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(musicProvider);
    final user = ref.watch(authControllerProvider).value;
    final busy = stage != null;
    final locked = busy || ticketId != null;
    final hasArtist = artist != null;
    final sending = busy && file != null;
    final showRetry = busy ? retryingRegistration : ticketId != null;
    return Theme(
      data: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.black,
          dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
          primary: Colors.black,
          surface: Colors.white,
          onSurface: Colors.black,
          error: const Color(0xffb3261e),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: Colors.black,
          contentTextStyle: TextStyle(
            color: Colors.white,
            fontFamily: 'Poppins',
            fontFamilyFallback: ['GoogleSansKhmer'],
          ),
        ),
        fontFamily: 'Poppins',
        fontFamilyFallback: const ['GoogleSansKhmer'],
        scaffoldBackgroundColor: _canvas,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line),
          ),
        ),
      ),
      child: PopScope(
        canPop: !sending,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: _canvas,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: !sending,
            centerTitle: true,
            title: const Text(
              'Creator Studio',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Sign out',
                icon: const Icon(Icons.logout_rounded, size: 21),
                onPressed: busy
                    ? null
                    : () => ref.read(authControllerProvider.notifier).logout(),
              ),
            ],
          ),
          bottomNavigationBar: !hasArtist
              ? null
              : NavigationBar(
                  selectedIndex: tab,
                  height: 70,
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0xffe4edff),
                  labelTextStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  onDestinationSelected: (i) {
                    FocusScope.of(context).unfocus();
                    setState(() => tab = i);
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.grid_view_rounded),
                      label: 'Overview',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.library_music_outlined),
                      label: 'Music',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.insights_rounded),
                      label: 'Audience',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.album_outlined),
                      label: 'Releases',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      label: 'Profile',
                    ),
                  ],
                ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  children: [
                    if (hasArtist && tab == 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: SegmentedButton<bool>(
                                segments: const [
                                  ButtonSegment(
                                    value: false,
                                    label: Text('Upload audio'),
                                  ),
                                  ButtonSegment(
                                    value: true,
                                    label: Text('Tracks'),
                                  ),
                                ],
                                showSelectedIcon: false,
                                selected: {showTracks},
                                onSelectionChanged: (s) =>
                                    setState(() => showTracks = s.first),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hasArtist && (tab != 1 || showTracks) && sending)
                      TextButton.icon(
                        onPressed: () => setState(() {
                          tab = 1;
                          showTracks = false;
                        }),
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: Text(stage!),
                      ),
                    Expanded(
                      child: !hasArtist || (tab == 1 && !showTracks)
                          ? ListView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                36,
                              ),
                              children: [
                                if (loading && !hasArtist)
                                  const LinearProgressIndicator()
                                else if (hasArtist || loadError == null) ...[
                                  if (!hasArtist) ...[
                                    const Text(
                                      'Create your artist profile',
                                      style: TextStyle(
                                        fontSize: 27,
                                        height: 1.25,
                                        color: _ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Hello ${user?.displayName ?? user?.email ?? "there"}. Set up your artist name before your first upload.',
                                      style: _hint,
                                    ),
                                    const SizedBox(height: 22),
                                    TextField(
                                      controller: name,
                                      enabled: !busy,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Artist name',
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: handle,
                                      enabled: !busy,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      decoration: const InputDecoration(
                                        labelText: 'Username',
                                        prefixText: '@',
                                        helperText: '3–32 letters, numbers or underscores',
                                        helperMaxLines: 2,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    FilledButton(
                                      style: _actionStyle,
                                      onPressed: busy ? null : create,
                                      child: const Text('Create profile'),
                                    ),
                                  ] else ...[
                                    if (file == null)
                                      _AudioPicker(onPick: locked ? null : pick)
                                    else ...[
                                      _AudioFile(
                                        name: file!.name,
                                        size: size,
                                        onRemove: locked
                                            ? null
                                            : () => setState(reset),
                                      ),
                                      const SizedBox(height: 22),
                                      TextField(
                                        controller: title,
                                        enabled: !locked,
                                        textInputAction: TextInputAction.done,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w400,
                                        ),
                                        decoration: const InputDecoration(
                                          labelText: 'Track title',
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton(
                                        style: _actionStyle,
                                        onPressed: busy ? null : upload,
                                        child: Text(
                                          showRetry
                                              ? 'Retry registration'
                                              : 'Upload',
                                        ),
                                      ),
                                      if (showRetry)
                                        TextButton(
                                          onPressed: busy ? null : startOver,
                                          child: const Text('Start over'),
                                        ),
                                    ],
                                  ],
                                  if (busy) ...[
                                    const SizedBox(height: 16),
                                    _UploadProgress(
                                      stage: stage!,
                                      progress: progress,
                                      cancel: transfer == null
                                          ? null
                                          : () => transfer?.cancel(),
                                    ),
                                  ],
                                  if (error != null) _Notice(error!, isError: true),
                                ],
                                if (loadError != null) ...[
                                  _Notice(loadError!, isError: true),
                                  TextButton(
                                    onPressed: loading || busy ? null : refresh,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ],
                            )
                          : switch (tab) {
                              0 || 2 => _Reports(
                                api: api,
                                days: days,
                                audience: tab == 2,
                                onDays: (d) => setState(() => days = d),
                              ),
                              1 => _tracks(api, revision),
                              3 => _albums(api),
                              _ => _profile(api),
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
