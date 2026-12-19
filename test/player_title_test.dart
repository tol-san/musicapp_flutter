import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/player_title.dart';

void main() {
  const title = 'She Lied 4T5 Again (Extended Version)';
  Widget header(String text, {bool reducedMotion = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reducedMotion),
      child: Center(
        child: SizedBox(width: 200, child: PlayerTitle(text, compact: false)),
      ),
    ),
  );

  testWidgets('Only overflowing titles scroll and the loop repeats', (t) async {
    await t.pumpWidget(header('Song'));
    final center = t.getCenter(find.text('Song'));
    await t.pump(const Duration(seconds: 1));
    expect(t.getCenter(find.text('Song')), center);
    await t.pumpWidget(header(title));
    await t.pump();
    final text = find.text(title);
    final start = t.getTopLeft(text).dx;
    final cycle = Duration(
      milliseconds: ((t.getSize(text).width + 32) * 32).round(),
    );
    await t.pump(const Duration(seconds: 1));
    expect(t.getTopLeft(text).dx, lessThan(start));
    await t.pump(cycle - const Duration(seconds: 1));
    expect(t.getTopLeft(text).dx, closeTo(start, .1));
    await t.pump(const Duration(seconds: 1));
    expect(t.getTopLeft(text).dx, lessThan(start));
  });

  testWidgets('Reduced motion allows manual scrolling', (t) async {
    await t.pumpWidget(header(title, reducedMotion: true));
    final text = find.text(title);
    final start = t.getTopLeft(text).dx;
    await t.pump(const Duration(seconds: 1));
    expect(t.getTopLeft(text).dx, start);
    await t.drag(find.byType(PlayerTitle), const Offset(-100, 0));
    expect(t.getTopLeft(text).dx, lessThan(start));
  });
}
