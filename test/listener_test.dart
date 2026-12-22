import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart' as media;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

class Catalog extends Fake implements MusicApi {
  @override
  final albumPreviews = CoverPreviews();
  @override
  final artistPhoto = ValueNotifier<({String url, Uint8List? bytes})?>(null);
  @override
  final pendingArtistPhoto = ValueNotifier<Uint8List?>(null);
  @override
  Future<String?> artist() async => null;

  @override
  Future<SongLyrics?> lyrics(int id) async => null;

  @override
  Future<Map<String, List<Track>>> homeSongs({bool fresh = false}) async => {};
  @override
  Future<void> savePlayback(Json data) async {}
  @override
  Future<Json?> playback() async => null;
  final requested = <int>[];
  final liked = <int>{};
  @override
  Future<void> like(int id, bool value) async {
    if (value) {
      liked.add(id);
    } else {
      liked.remove(id);
    }
  }

  @override
  Future<List<Track>> published() async => List.generate(
    49,
    (i) => Track({
      'id': i + 1,
      'title': 'Artist - Song $i',
      'status': 'ready',
      'visibility': 'public',
      'duration_sec': 180,
      if (i == 1) 'cover_url': 'https://media.example/cover.jpg',
    }),
  );
  @override
  Future<({String url, DateTime? expires})> streamDetails(int id) async =>
      (url: await stream(id), expires: null);
  @override
  Future<String> stream(int id) async {
    requested.add(id);
    return 'https://media.example/$id/master.m3u8';
  }
}

class Engine extends Fake implements AudioPlayer {
  final state = StreamController<PlayerState>.broadcast();
  final ticks = StreamController<Duration>.broadcast();
  @override
  Stream<Duration> get positionStream => ticks.stream;
  @override
  Stream<PlayerState> get playerStateStream => state.stream;
  @override
  Stream<PlayerException> get errorStream => const Stream.empty();
  String? source;
  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    expect(headers, isNull);
    source = url;
    return const Duration(minutes: 3);
  }

  @override
  Future<void> play() async {
    state.add(PlayerState(true, ProcessingState.ready));
  }

  @override
  Future<void> pause() async {
    state.add(PlayerState(false, ProcessingState.ready));
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    ticks.add(position!);
  }

  @override
  Future<void> dispose() async {
    await state.close();
    await ticks.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Default artwork is a readable bundled JPEG outside the cover cache',
    () async {
      final folder = await Directory.systemTemp.createTemp('noise7-art-');
      addTearDown(() => folder.delete(recursive: true));
      final uri = await prepareDefaultArtwork(directory: folder);
      final file = File.fromUri(uri!);
      expect((await file.readAsBytes()).take(3), [0xff, 0xd8, 0xff]);
      expect(await prepareDefaultArtwork(directory: folder), uri);
    },
  );

  for (final paused in [false, true]) {
    testWidgets(
      'Media controls and task removal while ${paused ? "paused" : "playing"}',
      (t) async {
        await t.binding.setSurfaceSize(const Size(375, 812));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final catalog = Catalog();
        final delayedCover = Completer<Uri>();
        final service = musicService = MusicService(
          defaultArt: Uri.file('/files/noise7-vinyl.jpg'),
          loadArtwork: (url) => delayedCover.future,
        );
        addTearDown(() => musicService = null);
        final engine = Engine();
        await t.pumpWidget(
          MaterialApp(
            home: HomePage(api: catalog, audio: engine),
          ),
        );
        await t.pumpAndSettle();
        expect(service.mediaItem.value, isNull);
        await t.tap(find.byTooltip('Play').first);
        await t.pump();
        expect(service.mediaItem.value?.title, 'Song 0');
        expect(service.mediaItem.value?.artist, 'Artist');
        expect(service.playbackState.value.playing, isTrue);
        expect(service.mediaItem.value?.artUri, service.defaultArt);
        final actions = service.playbackState.value.controls;
        await service.customAction(actions[3].customAction!.name);
        expect(
          service.playbackState.value.controls[3].label,
          'Turn off shuffle',
        );
        await service.customAction('shuffle');
        await service.customAction(actions[4].customAction!.name);
        expect(catalog.liked, {1});
        expect(
          service.playbackState.value.controls[4].androidIcon,
          'drawable/ic_music_saved',
        );
        final skip = service.skipToNext();
        expect(
          service.playbackState.value.processingState,
          media.AudioProcessingState.ready,
        );
        await skip;
        await t.pump();
        expect(service.mediaItem.value?.title, 'Song 1');
        expect(service.mediaItem.value?.artUri, service.defaultArt);
        await service.skipToPrevious();
        await t.pump();
        delayedCover.complete(Uri.file('/cache/old.jpg'));
        await t.pump();
        expect(service.mediaItem.value?.artUri, service.defaultArt);
        await service.pause();
        await t.pump();
        expect(service.mediaItem.value?.title, 'Song 0');
        expect(service.playbackState.value.playing, isFalse);
        expect(
          service.playbackState.value.processingState,
          media.AudioProcessingState.ready,
        );
        await service.seek(const Duration(seconds: 45));
        expect(service.playbackState.value.updatePosition.inSeconds, 45);
        engine.state.add(PlayerState(false, ProcessingState.buffering));
        await t.pump();
        await service.seek(const Duration(seconds: 12));
        expect(
          service.playbackState.value.processingState,
          media.AudioProcessingState.ready,
        );
        expect(service.playbackState.value.updatePosition.inSeconds, 12);
        expect(service.playbackState.value.speed, 0.0);
        engine.state.add(PlayerState(false, ProcessingState.ready));
        await t.pump();
        expect(service.playbackState.value.speed, 1.0);
        if (!paused) {
          await service.play();
          await t.pump();
          expect(service.playbackState.value.playing, isTrue);
        }
        await service.onTaskRemoved();
        await t.pump();
        expect(engine.state.isClosed, isTrue);
        expect(service.mediaItem.value, isNull);
        expect(
          service.playbackState.value.processingState,
          media.AudioProcessingState.idle,
        );
        expect(service.playbackState.value.playing, isFalse);
      },
    );
  }

  testWidgets(
    'Live catalog uses signed HLS and shares queue, position and playback',
    (t) async {
      await t.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final api = Catalog();
      final engine = Engine();
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: api, audio: engine),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
      }

      expect(api.requested, isEmpty);
      await tap(find.text('Song 0').first);
      expect(engine.source, 'https://media.example/1/master.m3u8');
      await tap(find.byTooltip('Pause'));
      await tap(find.byType(Slider));
      expect(find.text('1:30'), findsOneWidget);
      await tap(find.byTooltip('Play'));
      engine.state.add(PlayerState(true, ProcessingState.completed));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(api.requested, [1, 2]);
      await tap(find.byTooltip('Queue'));
      expect(t.getTopLeft(find.text('Queue')).dy, greaterThan(200));
      expect(find.byType(BottomSheet), findsOneWidget);
      await tap(find.text('Song 3').hitTestable());
      expect(api.requested, [1, 2, 4]);
      await tap(find.byTooltip('Close queue'));
      await tap(find.byTooltip('Back'));
      expect(find.byTooltip('Pause').hitTestable(), findsOneWidget);
      expect(find.text('Song 3').last.hitTestable(), findsOneWidget);
    },
  );
}
