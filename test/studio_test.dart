import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';
import 'package:musicapp_flutter/features/music/studio_page.dart';

final class _LyricsFile extends PlatformFile {
  _LyricsFile(this.name, this.text);
  @override
  final String name;
  final String text;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(utf8.encode(text));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LyricsPicker extends FilePickerPlatform {
  PlatformFile? selection;
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => selection;
}

class _Auth extends AuthController {
  @override
  Future<User?> build() async => User(id: 1, email: 'jay@example.org');
}

void main() {
  test(
    'authenticated artwork, ordering, scheduling and opt-in country payloads',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(headers: {'Authorization': 'Bearer studio'}));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            requests.add(r);
            if (r.path == '/tracks/5/cover') {
              h.resolve(
                Response(
                  requestOptions: r,
                  statusCode: 200,
                  data: <String, dynamic>{
                    'cover_url': 'https://media.example/track.jpg',
                  },
                ),
              );
              return;
            }
            h.resolve(Response(requestOptions: r, statusCode: 204));
          },
        ),
      );
      final api = MusicApi(dio, Dio());
      final time = DateTime(2030, 3, 1, 15, 45);
      await api.schedule(7, time, album: true);
      await api.schedule(5, null, album: false);
      await api.reorder(7, [5, 4]);
      await api.artwork(Uint8List.fromList([3, 7]), track: 5);
      await api.reportPlay(4, 30);
      await api.setListeningCountry('kh');
      await api.reportPlay(4, 30);
      await api.setListeningCountry(null);
      await api.reportPlay(4, 30);
      expect(
        requests.every((r) => r.headers['Authorization'] == 'Bearer studio'),
        isTrue,
      );
      expect(requests.first.path, '/albums/7/schedule');
      expect(requests.first.data, {
        'scheduled_at': time.toUtc().toIso8601String(),
      });
      expect(requests[1].method, 'DELETE');
      expect(requests[1].path, '/tracks/5/schedule');
      expect(requests[2].data, {
        'track_ids': [5, 4],
      });
      expect(requests[3].path, '/tracks/5/cover');
      expect(requests[3].data, [3, 7]);
      expect(requests[4].data.containsKey('country_code'), false);
      expect(requests[5].data['country_code'], 'KH');
      expect(requests[6].data.containsKey('country_code'), false);
    },
  );

  for (final state in [
    'empty',
    'processing',
    'private',
    'mixed',
    'singles',
    'scheduled singles',
  ]) {
    final mixed = state == 'mixed';
    final singles = state.endsWith('singles');
    testWidgets('album release controls: $state', (tester) async {
      final dio = Dio();
      final tracks = [
        for (final id in [1, 2])
          <String, dynamic>{
            'id': id,
            'title': 'Song $id',
            'status': 'ready',
            'visibility': singles || (mixed && id == 1) ? 'public' : 'private',
            if (mixed && id == 2)
              'scheduled_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(days: 1))
                  .toIso8601String(),
          },
      ];
      if (state == 'empty') tracks.clear();
      if (state == 'processing') tracks.first['status'] = 'processing';
      final album = {
        'id': 7,
        'title': 'Daybreak',
        if (state == 'scheduled singles')
          'scheduled_at': DateTime.now()
              .add(const Duration(days: 1))
              .toUtc()
              .toIso8601String(),
      };
      final releases = <Object?>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            if (r.path == '/albums/7/publish') {
              releases.add(r.data);
              album.remove('scheduled_at');
              album['published_at'] = DateTime.now().toUtc().toIso8601String();
              for (final t in tracks) {
                t['visibility'] = 'public';
                t.remove('scheduled_at');
              }
            }
            final data = switch (r.path) {
              '/me/artist' => {'name': 'Jay', 'username': 'jay', 'bio': ''},
              '/me/albums' => [album],
              '/me/albums/7' => {...album, 'tracks': tracks},
              _ => <String, dynamic>{},
            };
            h.resolve(Response(requestOptions: r, statusCode: 200, data: data));
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_Auth.new),
            musicProvider.overrideWithValue(MusicApi(dio, Dio())),
          ],
          child: const MaterialApp(home: StudioPage()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final target = find.text(label).last;
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('Music');
      await tap('Releases');
      await tap('Daybreak');
      expect(find.byTooltip('Refresh'), findsNothing);
      const action = 'Release album';
      if (state == 'scheduled singles') {
        expect(find.textContaining('Scheduled ·'), findsOneWidget);
      } else {
        expect(find.text('Draft'), findsOneWidget);
      }
      if (state == 'singles') {
        expect(find.text('Schedule release'), findsOneWidget);
      }
      expect(find.text(action).hitTestable(), findsOneWidget);
      if (state == 'empty' || state == 'processing') {
        expect(
          find.textContaining(
            state == 'empty'
                ? 'Add a track to release'
                : 'All private tracks must be ready',
          ),
          findsOneWidget,
        );
        await tap(action);
        expect(find.text('Release album now?'), findsNothing);
        expect(find.text('Schedule release'), findsNothing);
        expect(releases, isEmpty);
        await tester.pumpWidget(const SizedBox());
        return;
      }
      await tester.scrollUntilVisible(
        find.textContaining('Tracks ·'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final deleteY = tester.getTopLeft(find.text('Delete album')).dy;
      expect(
        deleteY,
        greaterThan(tester.getTopLeft(find.text('Change album cover')).dy),
      );
      expect(
        deleteY,
        lessThan(tester.getTopLeft(find.textContaining('Tracks ·')).dy),
      );
      await tester.scrollUntilVisible(
        find.text(mixed ? "Manage schedule" : action),
        -120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      if (mixed) {
        await tap('Manage schedule');
        expect(find.text('Cancel schedule'), findsOneWidget);
      }
      await tester.scrollUntilVisible(
        find.text(action),
        -120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tap(action);
      await tap('Cancel');
      expect(releases, isEmpty);
      await tap(action);
      await tap('Release now');
      expect(releases, [
        {
          'track_ids': singles
              ? <int>[]
              : mixed
              ? [2]
              : [1, 2],
        },
      ]);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text(action), findsNothing);
      expect(find.text('Manage schedule'), findsNothing);
    });
  }

  testWidgets(
    'studio navigation, reports, profile, track publishing and album order on a narrow screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(340, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dio = Dio();
      final requests = <RequestOptions>[];
      final song = {
        'id': 3,
        'title': 'First light',
        'status': 'ready',
        'visibility': 'private',
      };
      final album = {'id': 7, 'title': 'Daybreak'};
      final api = MusicApi(dio, Dio());
      final totals = {
        'plays': 15,
        'unique_listeners': 8,
        'follower_change': 1,
        'like_change': -2,
      };
      final stat = {...totals, ...song, 'likes': 11};
      final artist = {'name': 'Jay', 'username': 'jay', 'bio': 'Hello'};
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            requests.add(r);
            if (r.path == '/albums' && r.data['title'] == '') {
              h.reject(
                DioException(
                  requestOptions: r,
                  response: Response(
                    requestOptions: r,
                    statusCode: 400,
                    data: {'error': 'Invalid album title'},
                  ),
                ),
              );
              return;
            }
            final days = r.queryParameters['days'] ?? 30;
            final Object data = switch (r.path) {
              '/me/artist' => artist,
              '/me/tracks' => [
                song,
                {...song, 'id': 5, 'title': 'Pending', 'status': 'processing'},
                {...song, 'id': 6, 'title': 'Failed', 'status': 'failed'},
              ],
              '/tracks/3' => song,
              '/tracks/3/cover' => {
                'cover_url': song['cover_url'] =
                    'https://media.example/artwork/song.jpg',
              },
              '/albums/7/cover' => {
                'cover_url': album['cover_url'] =
                    'https://media.example/artwork/new.jpg',
              },
              '/me/albums' => [album],
              '/me/albums/7' => {
                ...album,
                'tracks': [
                  song,
                  {...song, 'id': 4, 'title': 'Moonrise', 'cover_url': null},
                ],
              },
              '/me/analytics' => {
                ...totals,
                'likes': 11,
                'followers': 18,
                'top_tracks': [stat],
                'tracks': [stat],
              },
              '/me/analytics/audience' => {
                'current': totals,
                'previous': totals,
                'change': {...totals, 'plays': 0, 'like_change': null},
                'engagement_tracked_since': '2026-01-01T00:00:00Z',
                'starts_at': '2026-01-01T00:00:00Z',
                'ends_at': '2026-01-08T00:00:00Z',
                'daily': [
                  for (int i = 0; i < days; i++)
                    {
                      ...totals,
                      'starts_at': DateTime.utc(
                        2026,
                        1,
                        i + 1,
                      ).toIso8601String(),
                    },
                ],
                'countries': [
                  {'country_code': 'KH', ...totals},
                ],
              },
              _ => <String, dynamic>{},
            };
            if (r.path == '/tracks/3/schedule') {
              if (r.method == 'PUT') {
                song['scheduled_at'] = r.data['scheduled_at'];
              } else {
                song.remove('scheduled_at');
              }
            }
            if (r.path == '/tracks/3/publish') song['visibility'] = 'public';
            if (r.path == '/me/artist' && r.method == 'PATCH') {
              artist['name'] = r.data['name'];
            }
            h.resolve(Response(requestOptions: r, statusCode: 200, data: data));
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_Auth.new),
            musicProvider.overrideWithValue(api),
          ],
          child: const MaterialApp(home: StudioPage()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String text) async {
        final f = find.text(text).last;
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('Overview');
      await tap('7 days');
      expect(requests.last.queryParameters['days'], 7);
      expect(find.text('First light'), findsOneWidget);
      await tap('Audience');
      expect(requests.last.path, '/me/analytics/audience');
      expect(requests.last.queryParameters['days'], 7);
      await tap('Net likes');
      expect(find.textContaining('A full comparison'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('KH'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('KH'), findsOneWidget);
      await tap('Music');
      await tap('Tracks');
      expect(
        find.image(const AssetImage('assets/images/home/track_note.png')),
        findsNWidgets(3),
      );
      expect(find.text('Publish'), findsOneWidget);
      await tap('Publish');
      await tap('Cancel');
      expect(requests.any((r) => r.path == '/tracks/3/publish'), isFalse);
      await tap('First light');
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      final preview = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is ResizeImage &&
            (widget.image as ResizeImage).imageProvider is MemoryImage,
      );
      final trackUpload = api.artwork(png, track: 3);
      await tester.pumpAndSettle();
      await trackUpload;
      expect(requests.last.path, '/tracks/3/cover');
      expect(requests.last.method, 'PUT');
      expect(preview, findsOneWidget);
      await tap('Edit track');
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.widgetWithText(AppBar, 'Edit track'), findsOneWidget);
      final titleField = find.byKey(const ValueKey('Title'));
      await tester.enterText(titleField, 'Discard this');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        requests.where((r) => r.method == 'PATCH' && r.path == '/tracks/3'),
        isEmpty,
      );
      await tap('Edit track');
      expect(find.text('First light'), findsOneWidget);
      await tester.enterText(titleField, 'New title');
      await tap('Save');
      expect(
        requests
            .singleWhere((r) => r.method == 'PATCH' && r.path == '/tracks/3')
            .data['title'],
        'New title',
      );
      final previousPicker = FilePickerPlatform.instance;
      final picker = _LyricsPicker();
      FilePickerPlatform.instance = picker;
      addTearDown(() => FilePickerPlatform.instance = previousPicker);
      final uploads = requests.where((r) => r.path == '/me/tracks/3/lyrics');
      await tap('Upload lyrics');
      expect(uploads, isEmpty);
      picker.selection = _LyricsFile('audio.mp3', 'invalid');
      await tap('Upload lyrics');
      expect(
        find.text('Choose a TXT, LRC, SRT, VTT or TTML file.'),
        findsOneWidget,
      );
      expect(uploads, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      const source = '[00:00.50] First\n[00:04.25] Second';
      picker.selection = _LyricsFile('song.LRC', source);
      await tap('Upload lyrics');
      expect(uploads.single.method, 'PUT');
      expect(uploads.single.data, {'lyrics': source, 'format': 'lrc'});
      expect(find.text('Lyrics uploaded.'), findsOneWidget);
      for (final file in {
        'txt': 'First\nSecond',
        'srt': '1\n00:00:01,000 --> 00:00:02,000\nFirst',
        'vtt': 'WEBVTT\n\n00:01.000 --> 00:02.000\nFirst',
        'ttml': '<tt><body><p begin="1s">First</p></body></tt>',
      }.entries) {
        picker.selection = _LyricsFile('song.${file.key}', file.value);
        await tap('Upload lyrics');
        expect(uploads.last.data, {'lyrics': file.value, 'format': file.key});
      }
      expect(uploads.length, 5);
      await tap('Schedule release');
      await tap('OK');
      await tap('OK');
      await tap('Schedule');
      expect(find.textContaining('Scheduled ·'), findsOneWidget);
      await tap('Cancel schedule');
      await tap('Clear schedule');
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Publish now'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      await tap('Publish');
      await tap('Publish');
      expect(find.text('Published'), findsOneWidget);
      expect(find.text('Publish'), findsNothing);
      expect(
        requests.where((r) => r.path == '/tracks/3/publish'),
        hasLength(1),
      );
      await tap('Releases');
      await tap('Create album');
      await tap('Save');
      expect(
        tester.widget<Text>(find.text('Invalid album title')).style?.color,
        const Color(0xffb3261e),
      );
      await tester.enterText(find.byKey(const ValueKey('Title')), 'Sunset');
      await tap('Optional');
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await tap('OK');
      await tester.tap(find.byTooltip('Clear release date'));
      await tester.pumpAndSettle();
      await tap('Optional');
      await tap('15');
      await tap('OK');
      final date = tester
          .widget<Text>(find.textContaining(RegExp(r'^\d{4}-\d{2}-15$')))
          .data;
      await tap('Save');
      expect(requests.lastWhere((r) => r.path == '/albums').data, {
        'title': 'Sunset',
        'release_date': date,
      });
      final defaultAlbum = find.image(
        const AssetImage('assets/images/home/vinyl.jpg'),
      );
      expect(defaultAlbum, findsOneWidget);
      await tap('Daybreak');
      expect(defaultAlbum, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Add tracks'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final albumTitle = tester.widget<Text>(find.text('Moonrise'));
      expect(albumTitle.maxLines, 1);
      expect(albumTitle.style?.fontSize, 13);
      expect(find.byType(Divider), findsWidgets);
      await tap('Add tracks');
      expect(find.byType(Divider), findsAtLeastNWidgets(2));
      final pickerTitle = tester.widget<Text>(find.text('Pending').last);
      expect(pickerTitle.maxLines, 1);
      expect(pickerTitle.style?.fontSize, 13);
      expect(find.text('Add (0)'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('Add (1)'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile).at(1));
      await tester.pumpAndSettle();
      expect(find.text('Add (2)'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      final upload = api.artwork(png, album: 7);
      await tester.pumpAndSettle();
      await upload;
      expect(requests.last.method, 'PUT');
      expect(requests.last.path, '/albums/7/cover');
      expect(preview, findsNWidgets(2));
      expect(defaultAlbum, findsNothing);
      await tester.scrollUntilVisible(
        find.text('Reorder tracks'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tap('Reorder tracks');
      await tester.tap(find.byTooltip('Move down').first);
      await tester.pumpAndSettle();
      await tap('Save order');
      expect(requests.firstWhere((r) => r.path == '/albums/7/order').data, {
        'track_ids': [4, 3],
      });
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(preview, findsOneWidget);
      await tap('Profile');
      await tap('Edit profile');
      await tester.enterText(find.byType(TextFormField).first, 'New name');
      await tap('Save');
      expect(find.text('New name'), findsOneWidget);
    },
  );
}
