import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'listener_test.dart' show Engine;

class _Catalog extends MusicApi {
  _Catalog({bool offline = false, int? unavailable}) : super(Dio(), Dio()) {
    const album = {'id': 7, 'title': 'First Light'};
    Json song(int id) => {
      'id': id,
      'title': 'Track $id',
      'album_id': 7,
      'album': album,
      'visibility': 'public',
      'status': 'ready',
      'duration_sec': 180,
    };
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, handler) {
          if (r.path == '/albums/7' && unavailable != null) {
            handler.reject(
              DioException(
                requestOptions: r,
                type: DioExceptionType.badResponse,
                response: Response(requestOptions: r, statusCode: unavailable),
              ),
            );
            return;
          }
          final data = switch (r.path) {
            '/tracks' => [song(1), song(2)],
            '/albums' when !offline => [
              {
                ...album,
                'artist': {'name': 'Maya'},
              },
            ],
            '/albums/7' when !offline => {
              ...album,
              'tracks': [song(101), song(1)],
            },
            '/albums/7/cover' => {'cover_url': 'https://media.example/new.jpg'},
            '/home' => {'sections': []},
            _ => null,
          };
          if (data == null) {
            handler.reject(DioException(requestOptions: r));
          } else {
            handler.resolve(
              Response(requestOptions: r, data: data, statusCode: 200),
            );
          }
        },
      ),
    );
  }
  @override
  Future<String?> artist() async => null;
  @override
  Future<SongLyrics?> lyrics(int id) async => null;
  @override
  Future<({String url, DateTime? expires})> streamDetails(int id) async =>
      (url: await stream(id), expires: null);
  @override
  Future<String> stream(int id) async =>
      'https://media.example/$id/master.m3u8';
}

void main() {
  for (final status in [403, 404]) {
    testWidgets('Album $status never falls back to old tracks', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(
            api: _Catalog(unavailable: status),
            audio: Engine(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final album = find.text('First Light').first;
      await t.ensureVisible(album);
      await t.pumpAndSettle();
      await t.tap(album.hitTestable());
      await t.pumpAndSettle();
      expect(find.text('Showing cached songs. Retry'), findsNothing);
      expect(find.text('Track 2'), findsNothing);
      expect(find.text('Couldn’t load songs. Retry'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
  for (final playlist in [false, true]) {
    testWidgets(
      'Pinned controls on a short ${playlist ? "playlist" : "album"} at phone width',
      (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final engine = Engine();
        await t.pumpWidget(
          MaterialApp(
            home: HomePage(api: _Catalog(), audio: engine),
          ),
        );
        await t.pumpAndSettle();
        if (playlist) {
          await t.tap(find.text('Playlist'));
          await t.pumpAndSettle();
        }
        final title = playlist ? 'VannDa Mix' : 'First Light';
        await t.tap(find.text(title).first);
        await t.pumpAndSettle();
        final play = find.byTooltip('Play collection');
        final initial = t.getCenter(play).dy;
        expect(find.byKey(const ValueKey('collapsed-title')), findsNothing);
        await t.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -600),
        );
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('collapsed-title')), findsOneWidget);
        expect(t.getCenter(play).dy, lessThan(initial));
        expect(play.hitTestable(), findsOneWidget);
        await t.tap(find.byTooltip('Save $title'));
        await t.pumpAndSettle();
        expect(find.byTooltip('Unsave $title'), findsOneWidget);
        await t.tap(play);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        expect(engine.source, isNotNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'Home shows saved artwork even when upload finishes after returning from Studio',
    (t) async {
      final api = _Catalog();
      final data = (await t.runAsync(
        () => rootBundle.load('assets/images/home/flowers.jpg'),
      ))!.buffer.asUint8List();
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: api, audio: Engine(), onProfile: () async {}),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Creator Studio'));
      await t.pumpAndSettle();
      final upload = api.artwork(data, album: 7);
      await t.pumpAndSettle();
      await upload;
      await t.pumpAndSettle();
      final albumCard = find
          .ancestor(
            of: find.text('First Light'),
            matching: find.byType(InkWell),
          )
          .first;
      final image = t.widget<Image>(
        find.descendant(of: albumCard, matching: find.byType(Image)),
      );
      final source = (image.image as ResizeImage).imageProvider as MemoryImage;
      expect(source.bytes, same(data));
      await t.pumpWidget(const SizedBox());
    },
  );

  for (final offline in [false, true]) {
    testWidgets(
      offline
          ? 'Cached tracks yield one album when album requests fail'
          : 'Open a published album and play a track outside the first page',
      (t) async {
        await t.binding.setSurfaceSize(const Size(375, 812));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final engine = Engine();
        await t.pumpWidget(
          MaterialApp(
            home: HomePage(
              api: _Catalog(offline: offline),
              audio: engine,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Albums'), findsOneWidget);
        expect(find.text('First Light'), findsOneWidget);
        if (!offline) expect(find.text('Maya'), findsOneWidget);
        await t.tap(find.text('First Light'));
        await t.pumpAndSettle();
        expect(find.text('2 songs  •  6 min'), findsOneWidget);
        expect(find.text('Shuffle'), findsOneWidget);
        expect(engine.source, isNull);
        final id = offline ? 2 : 101;
        await t.ensureVisible(find.text('Track $id').last);
        await t.pumpAndSettle();
        await t.tap(find.text('Track $id').last);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
        expect(engine.source, 'https://media.example/$id/master.m3u8');
        await t.pageBack();
        await t.pumpAndSettle();
        expect(find.text('Albums'), findsOneWidget);
        await t.tap(find.byTooltip('Next'));
        await t.pumpAndSettle();
        expect(engine.source, 'https://media.example/1/master.m3u8');
        await t.tap(find.byTooltip('Next'));
        await t.pumpAndSettle();
        expect(engine.source, 'https://media.example/$id/master.m3u8');
        await t.tap(find.byTooltip('Previous'));
        await t.pumpAndSettle();
        expect(engine.source, 'https://media.example/1/master.m3u8');
        await t.tap(find.byTooltip('Previous'));
        await t.pumpAndSettle();
        expect(engine.source, 'https://media.example/$id/master.m3u8');
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
