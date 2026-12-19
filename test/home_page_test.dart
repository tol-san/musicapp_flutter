import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';

void main() {
  testWidgets('Player background extends behind Android navigation', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    t.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: HomePage()));
    final bar = find
        .ancestor(
          of: find.byIcon(Icons.skip_next_rounded),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        )
        .first;
    final style = t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(bar).value;
    expect(style.systemNavigationBarColor, Colors.transparent);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    expect(t.getBottomLeft(bar).dy, 844);
    expect(
      t.getBottomLeft(find.text('Playlist').last).dy,
      lessThanOrEqualTo(796),
    );
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets('Home shelves and fixed player at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(home: HomePage(onProfile: () => opened = true)),
      );
      await tester.tap(find.byTooltip('Creator Studio'));
      expect(opened, isTrue);
      final player = find.byIcon(Icons.skip_next_rounded);
      final position = tester.getCenter(player);
      await tester.drag(find.text('Calmness'), const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(find.text('Unplugged').hitTestable(), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ocean Eyes'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Ocean Eyes')).dy,
        lessThan(position.dy - 32),
      );
      expect(tester.getCenter(player), position);
      expect(tester.takeException(), isNull);
    });
  }
}
