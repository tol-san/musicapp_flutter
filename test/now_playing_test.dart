import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';

void main() {
  testWidgets(
    'Queue expands, edits playback order and pauses on the sleep timer',
    (t) async {
      await t.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: HomePage()));
      Future<void> wait() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
      }

      Future<void> tap(Finder f) async {
        await t.tap(f);
        await wait();
      }

      await tap(find.text('Monster').last);
      await tap(find.byTooltip('Queue'));
      final heading = find.text('Queue');
      expect(t.getTopLeft(heading).dy, greaterThan(270));
      final footer = t.getCenter(find.text('Timer'));
      await t.drag(heading, const Offset(0, -350));
      await wait();
      expect(t.getTopLeft(heading).dy, lessThan(60));
      expect(t.getCenter(find.text('Timer')), footer);
      final handles = find.byType(ReorderableDragStartListener);
      final first = t.getCenter(handles.first);
      final gesture = await t.startGesture(first);
      await t.pump(const Duration(milliseconds: 100));
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(0, 9));
        await t.pump(const Duration(milliseconds: 32));
      }
      await gesture.up();
      await wait();
      expect(
        t.getTopLeft(find.text('Golden Hour').hitTestable()).dy,
        lessThan(t.getTopLeft(find.text('Midnight City').hitTestable()).dy),
      );
      await tap(find.text('Edit'));
      await tap(find.byTooltip('Remove Midnight City'));
      await tap(find.text('Done'));
      await tap(find.text('Mix'));
      await tap(find.text('3 seconds'));
      await tap(find.text('Shuffle'));
      await tap(find.text('Shuffle'));
      await tap(find.text('Repeat'));
      await tap(find.text('Timer'));
      await tap(find.text('5 minutes'));
      await t.pump(const Duration(minutes: 5));
      await t.pump();
      expect(find.byTooltip('Play current song'), findsOneWidget);
      await tap(find.byTooltip('Close queue'));
      await tap(find.byTooltip('Next'));
      expect(find.text('Golden Hour').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Scrolling pins playback controls and returns to the full cover',
    (t) async {
      await t.binding.setSurfaceSize(const Size(375, 812));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: HomePage()));
      await t.tap(find.text('Monster').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      final cover = find.byKey(const ValueKey('cover-rotation'));
      final bar = find.byKey(const ValueKey('compact-player'));
      expect(cover.hitTestable(), findsOneWidget);
      expect(bar, findsNothing);
      await t.drag(cover, const Offset(0, -920));
      await t.pump(const Duration(seconds: 1));
      expect(t.getTopLeft(bar).dy, 0);
      expect(find.text('Credits'), findsNothing);
      expect(find.text('Up next').hitTestable(), findsOneWidget);
      await t.tap(find.descendant(of: bar, matching: find.byTooltip('Pause')));
      await t.pumpAndSettle();
      expect(
        find.descendant(of: bar, matching: find.byTooltip('Play')),
        findsOneWidget,
      );
      await t.tap(find.byTooltip('Back to top'));
      await t.pumpAndSettle();
      expect(cover.hitTestable(), findsOneWidget);
      expect(bar, findsNothing);
      expect(find.byTooltip('Play').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('Player expands the mini cover and fades in', (t) async {
    await t.pumpWidget(const MaterialApp(home: HomePage()));
    await t.tap(find.text('Monster').last);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final back = find.byTooltip('Back');
    final route = ModalRoute.of(t.element(back));
    expect(route, isA<PageRouteBuilder<void>>());
    final page = route as PageRouteBuilder<void>;
    expect(page.transitionDuration, const Duration(milliseconds: 360));
    expect(page.reverseTransitionDuration, const Duration(milliseconds: 300));
    expect(find.byType(Hero), findsNWidgets(2));
    expect(
      find.ancestor(of: back, matching: find.byType(FadeTransition)),
      findsWidgets,
    );
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(back);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(back, findsNothing);
    expect(find.text('Monster').last.hitTestable(), findsOneWidget);
  });

  for (final size in [
    const Size(320, 568),
    const Size(375, 812),
    const Size(430, 932),
  ]) {
    testWidgets('Player and Home share the preview queue at $size', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: HomePage()));
      Future<void> tap(Finder target) async {
        await t.tap(target);
        await t.pump();
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
      }

      await tap(find.text('Monster').last);
      expect(find.byType(ClipOval), findsWidgets);
      expect(find.text('Lyrics'), findsNothing);
      expect(find.text('Try again'), findsNothing);
      double angle() => t
          .widget<RotationTransition>(
            find.byKey(const ValueKey('cover-rotation')),
          )
          .turns
          .value;
      final start = angle();
      await t.pump(const Duration(milliseconds: 39600));
      expect(angle(), closeTo((start + 0.1) % 1, 0.001));
      await tap(find.byTooltip('Pause'));
      final paused = angle();
      await t.pump(const Duration(seconds: 2));
      expect(angle(), paused);
      await tap(find.byTooltip('Play'));
      await t.pump(const Duration(seconds: 3));
      expect(angle(), closeTo((paused + 0.1) % 1, 0.001));
      expect(find.text('2:24'), findsOneWidget);
      expect(find.text('3:24'), findsOneWidget);
      await tap(find.byTooltip('Like'));
      expect(find.byTooltip('Unlike'), findsOneWidget);
      await tap(find.byType(Slider));
      expect(find.text('1:42'), findsOneWidget);
      await tap(find.byTooltip('Next'));
      expect(find.text('Midnight City').hitTestable(), findsOneWidget);
      await tap(find.byTooltip('Queue'));
      await tap(find.text('Golden Hour').hitTestable());
      await tap(find.byTooltip('Pause current song'));
      await tap(find.byTooltip('Close queue'));
      await tap(find.byTooltip('Back'));
      expect(find.byTooltip('Play'), findsOneWidget);
      expect(find.text('Golden Hour').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
