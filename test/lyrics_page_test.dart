import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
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
  ArtistProfile? profile;
  Completer<ArtistProfile?>? pending;
  String? photo;
  String description = '';
  final profiles = <int>[];
  @override
  Future<ArtistProfile?> artistProfile(int id) async {
    profiles.add(id);
    if (pending != null) return pending!.future;
    return profile;
  }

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
      'description': description,
      'status': 'ready',
      'visibility': 'public',
      'duration_sec': 180,
      'artist_details': [
        {'id': 7, 'name': 'River', 'role': 'main', 'image_url': photo},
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
  test(
    'Public artist profile reads photo and bio from the credited ID',
    () async {
      final client = Dio();
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            expect(options.path, '/artists/7');
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: <String, dynamic>{
                  'id': 7,
                  'image_url': 'https://media.example/artist.jpg',
                  'bio': ' Singer  ',
                  'monthly_listeners': 16160468,
                  'track_count': 83,
                  'album_count': 4,
                  'first_release_year': 1999,
                  'tracks': [],
                },
              ),
            );
          },
        ),
      );
      final api = MusicApi(client, Dio());
      final profile = (await api.artistProfile(7))!;
      expect(profile.imageUrl, 'https://media.example/artist.jpg');
      expect(profile.bio, 'Singer');
      expect(profile.monthlyListeners, 16160468);
      expect(profile.trackCount, 83);
      expect(profile.albumCount, 4);
      expect(profile.firstReleaseYear, 1999);
    },
  );

  testWidgets(
    'Opening a photo before the artist request completes still loads the bio',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      const url = 'https://media.example/river.jpg';
      final image = (await t.runAsync(
        () => createTestImage(width: 128, height: 128),
      ))!;
      const key = CachedNetworkImageProvider(url);
      imageCache.putIfAbsent(
        key,
        () =>
            OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))),
      );
      addTearDown(() => imageCache.evict(key));
      final api = _Songs()
        ..photo = url
        ..pending = Completer<ArtistProfile?>();
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: api, audio: Engine()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Song 0').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      final open = find.text('Artist details');
      await Scrollable.ensureVisible(t.element(open), alignment: .6);
      await t.pump();
      await t.tap(open);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(AppBar), findsOneWidget);
      api.pending!.complete(
        const ArtistProfile(bio: 'From the artist', monthlyListeners: 54),
      );
      await t.pump();
      await t.pump();
      expect(find.text('From the artist'), findsOneWidget);
      expect(find.text('54'), findsOneWidget);
      expect(api.profiles, [7]);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Song descriptions remain visible without credits or a bio', (
    t,
  ) async {
    final api = _Songs()..description = 'Recorded live in Phnom Penh.';
    await t.pumpWidget(
      MaterialApp(
        home: HomePage(api: api, audio: Engine()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Song 0').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(find.text('About the artist'), findsNothing);
    expect(find.text('About this song'), findsOneWidget);
    expect(find.text(api.description), findsOneWidget);
    expect(find.text('Credits'), findsNothing);
    expect(find.text('Main Artist'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Artist profile and follow control remain available without credits',
    (t) async {
      final bio = List.filled(30, 'River is a singer.').join(' ');
      final api = _Songs()
        ..profile = ArtistProfile(
          bio: bio,
          monthlyListeners: 16160468,
          trackCount: 83,
          albumCount: 4,
          firstReleaseYear: 1999,
        );
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: api, audio: Engine()),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Song 0').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(find.text('About the artist'), findsOneWidget);
      expect(t.widget<Text>(find.text(bio)).maxLines, 4);
      expect(find.text('16.2M monthly listeners'), findsOneWidget);
      await t.ensureVisible(find.text('Follow').first);
      await t.pump();
      await t.tap(find.text('Follow').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Following'), findsOneWidget);
      await t.ensureVisible(find.text('See more'));
      await t.pump();
      await t.tap(find.text('See more'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(find.text('16,160,468'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text(bio),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.text(bio)).maxLines, isNull);
      await t.scrollUntilVisible(
        find.text('Artist details'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('83 published tracks'), findsOneWidget);
      await t.pageBack();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Show all'), findsNothing);
      expect(find.text('Credits'), findsNothing);
      expect(find.text('Featured Artist'), findsNothing);
      expect(api.profiles, [7]);
      await t.pumpWidget(const SizedBox());
    },
  );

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
        t.widget<Text>(find.text('Cue $i').last).style?.color == Colors.white;
    await t.tap(find.text('Song 0').first);
    await settle();
    await t.tap(find.text('Lyrics').hitTestable());
    await settle();
    expect(active(0), isFalse);
    await position(500);
    expect(active(0), isTrue);
    await position(20500);
    expect(active(0), isFalse);
    expect(active(20), isTrue);
    expect(
      t.getTopLeft(find.text('Cue 20').last).dy,
      inInclusiveRange(100, 350),
    );
    await t.tap(find.text('Lyrics').hitTestable());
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
      final api = _Songs()
        ..profile = const ArtistProfile(bio: 'River biography');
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
      await tap(find.text('Lyrics').hitTestable());
      expect(find.text('About the artist'), findsOneWidget);
      expect(find.text(api.lines), findsOneWidget);
      await tap(find.byTooltip('Like').hitTestable());
      expect(api.liked, {1});
      await tap(find.text('Lyrics').hitTestable());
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
      expect(find.text('Featured Artist'), findsNothing);
      await tap(find.text('Follow'));
      expect(api.following, isTrue);
      await tap(find.text('Following'));
      expect(api.following, isFalse);
      final song = find.byTooltip('Play Song 1');
      // Center the track below the pinned player on small screens.
      await Scrollable.ensureVisible(t.element(song), alignment: .5);
      await t.pump();
      await tap(song);
      expect(api.requested.last, 2);
      expect(find.text('Lyrics unavailable for this song.'), findsNothing);
      expect(find.text('Lyrics'), findsNothing);
      expect(find.text('Try again'), findsNothing);
      expect(find.text(api.lines), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
