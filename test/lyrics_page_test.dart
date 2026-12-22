import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'listener_test.dart' show Catalog, Engine;

class _Songs extends Catalog {
  final lines = List.generate(
    30,
    (i) => 'Line ${i + 1} from the catalog',
  ).join('\n');
  bool following = false;

  @override
  Future<SongLyrics?> lyrics(int id) async =>
      id == 1 ? SongLyrics(lines) : null;
  @override
  Future<bool> isFollowing(int artistId) async => following;
  @override
  Future<void> setFollowing(int artistId, bool value) async {
    expect(artistId, 7);
    following = value;
  }

  @override
  Future<List<Track>> published() async => List.generate(
    4,
    (i) => Track({
      'id': i + 1,
      'title': 'Song $i',
      'artists': 'River',
      'status': 'ready',
      'visibility': 'public',
      'duration_sec': 180,
      'artist_details': [
        {'id': 7, 'name': 'River', 'role': 'main'},
        {'id': 9, 'name': 'Sky', 'role': 'featured'},
      ],
    }),
  );
}

class _TimedSongs extends _Songs {
  @override
  Future<SongLyrics?> lyrics(int id) async => SongLyrics.fromJson({
    'lyrics': lines,
    'lines': [
      for (var i = 0; i < 50; i++)
        {'start_ms': 500 + i * 1000, 'text': 'Cue $i'},
    ],
  });
}

void main() {
  test('subtitle highlighting stops in gaps and after the final line', () {
    final song = SongLyrics.fromJson({
      'lyrics': 'A\nB',
      'lines': [
        {'start_ms': 250, 'end_ms': 900, 'text': 'A'},
        {'start_ms': 1205, 'end_ms': 2000, 'text': 'B'},
      ],
    });
    expect([250, 899, 900, 1205, 2000, 300].map(song.lineAt), [
      0,
      0,
      -1,
      1,
      -1,
      0,
    ]);
  });

  test('millisecond timing boundaries and legacy text', () {
    final song = SongLyrics.fromJson({
      'lyrics': 'A\nB',
      'lines': [
        {'start_ms': 250, 'text': 'A'},
        {'start_ms': 1205, 'text': 'B'},
      ],
    });
    expect([249, 250, 1204, 1205, 2000, 0].map(song.lineAt), [
      -1,
      0,
      0,
      1,
      1,
      -1,
    ]);
    expect(SongLyrics.fromJson({'lyrics': 'plain'}).lines, isEmpty);
  });

  testWidgets('timed lyrics follow audio in the preview and full reader', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final engine = Engine();
    await t.pumpWidget(
      MaterialApp(
        home: HomePage(api: _TimedSongs(), audio: engine),
      ),
    );
    await t.pumpAndSettle();
    Future<void> settle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
    }

    Future<void> position(int ms) async {
      engine.ticks.add(Duration(milliseconds: ms));
      await settle();
      await settle();
    }

    bool active(int i) =>
        t.widget<Text>(find.text('Cue $i')).style?.color == Colors.white;
    await t.tap(find.text('Song 0').first);
    await settle();
    await t.tap(find.text('Lyrics'));
    await settle();
    expect(active(0), isFalse);
    await position(500);
    expect(active(0), isTrue);
    await position(20500);
    expect(active(0), isFalse);
    expect(active(20), isTrue);
    expect(t.getTopLeft(find.text('Cue 20')).dy, inInclusiveRange(100, 350));
    await t.tap(find.text('Lyrics'));
    await settle();
    expect(find.byTooltip('Share song'), findsOneWidget);
    await position(40500);
    expect(active(40), isTrue);
    expect(t.getTopLeft(find.text('Cue 40')).dy, inInclusiveRange(120, 530));
    await t.tap(find.byTooltip('Pause'));
    await settle();
    await t.pump(const Duration(seconds: 3));
    expect(active(40), isTrue);
    await position(1500);
    expect(active(1), isTrue);
    expect(t.getTopLeft(find.text('Cue 1')).dy, inInclusiveRange(80, 300));
    await position(0);
    expect(active(1), isFalse);
    expect(t.takeException(), isNull);
  });

  for (final size in [const Size(320, 568), const Size(375, 812)]) {
    testWidgets('Song info, full lyrics and related playback at $size', (
      t,
    ) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      final api = _Songs();
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: api, audio: Engine()),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
      }

      await tap(find.text('Song 0').first);
      await tap(find.text('Lyrics'));
      expect(find.text(api.lines), findsOneWidget);
      await tap(find.byTooltip('Like'));
      expect(api.liked, {1});
      await tap(find.text('Lyrics'));
      expect(find.byTooltip('Share song'), findsOneWidget);
      await tap(find.byTooltip('Pause'));
      expect(find.byTooltip('Play'), findsOneWidget);
      await tap(find.byType(Slider));
      final start = t.getTopLeft(find.text(api.lines)).dy;
      await t.dragFrom(size.center(Offset.zero), const Offset(0, -240));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text(api.lines)).dy, lessThan(start));
      await tap(find.byTooltip('Collapse lyrics'));
      await t.ensureVisible(find.text('Follow'));
      await t.pumpAndSettle();
      expect(find.text('Featured Artist'), findsOneWidget);
      await tap(find.text('Follow'));
      expect(api.following, isTrue);
      await tap(find.text('Following'));
      expect(api.following, isFalse);
      final song = find.byTooltip('Play Song 1');
      await t.ensureVisible(song);
      await tap(song);
      expect(api.requested.last, 2);
      expect(find.text('Lyrics unavailable for this song.'), findsOneWidget);
      expect(find.text(api.lines), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
