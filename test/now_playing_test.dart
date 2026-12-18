import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';

void main() {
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
        await t.pumpAndSettle();
      }

      await tap(find.text('Monster').last);
      expect(find.text('2:24'), findsOneWidget);
      expect(find.text('3:24'), findsOneWidget);
      await tap(find.byTooltip('Like'));
      expect(find.byTooltip('Unlike'), findsOneWidget);
      await tap(find.byType(Slider));
      expect(find.text('1:42'), findsOneWidget);
      await tap(find.byTooltip('Next'));
      expect(find.text('Midnight City'), findsOneWidget);
      await tap(find.byTooltip('Queue'));
      await tap(find.text('Golden Hour'));
      await tap(find.byTooltip('Pause'));
      await tap(find.byTooltip('Back'));
      expect(find.byTooltip('Play'), findsOneWidget);
      expect(find.text('Golden Hour').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
