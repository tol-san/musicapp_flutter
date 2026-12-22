import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';

void main() {
  testWidgets(
    'Home and Search share dark mode and the search field stays pinned',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: HomePage()));
      Brightness brightness() =>
          Theme.of(t.element(find.byType(Scaffold))).brightness;
      Brightness? statusIcons() => t
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find
                .ancestor(
                  of: find.byType(Scrollable).first,
                  matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
                )
                .first,
          )
          .value
          .statusBarIconBrightness;
      expect(brightness(), Brightness.dark);
      await t.tap(find.text('Search'));
      await t.pumpAndSettle();
      expect(brightness(), Brightness.dark);
      expect(statusIcons(), Brightness.light);
      final field = find.text('Artists, songs, or albums');
      final position = t.getCenter(field);
      await t.drag(find.text('Discover new music'), const Offset(0, -380));
      await t.pumpAndSettle();
      expect(t.getCenter(field), position);
      await t.tap(field);
      await t.pumpAndSettle();
      expect(find.text('Recents'), findsOneWidget);
      expect(brightness(), Brightness.dark);
      await t.enterText(find.byType(TextField), 'VannDa');
      await t.pumpAndSettle();
      expect(find.text('Time To Rise'), findsOneWidget);
      expect(brightness(), Brightness.dark);
      await t.tap(find.text('Home'));
      await t.pumpAndSettle();
      expect(brightness(), Brightness.dark);
      expect(statusIcons(), Brightness.light);
    },
  );

  testWidgets(
    'Music shelves open local results and the search bar stays pinned',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: HomePage()));
      await t.tap(find.text('Search'));
      await t.pumpAndSettle();
      expect(find.text('Discover new music'), findsOneWidget);
      expect(find.text('Playlists from our editors'), findsOneWidget);
      await t.tap(find.text('New Music\nFriday'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Save New Music Friday'), findsOneWidget);
      await t.tap(find.byTooltip('Back to browse'));
      await t.pumpAndSettle();
      Future<void> scrollTo(String name) async {
        await t.scrollUntilVisible(
          find.text(name),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        expect(
          find.text('Artists, songs, or albums').hitTestable(),
          findsOneWidget,
        );
      }

      await scrollTo('Explore all categories');
      await t.tap(find.text('Explore all categories'));
      await t.pumpAndSettle();
      await scrollTo('Summer');
      await scrollTo('Your Artist Mixes');
      expect(find.text('VannDa Mix').hitTestable(), findsOneWidget);
      await t.tap(find.text('VannDa Mix'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Save VannDa Mix'), findsOneWidget);
    },
  );

  testWidgets('Browse music, filter local results and manage recents', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(const MaterialApp(home: HomePage()));
    Future<void> tap(Finder target) async {
      await t.tap(target);
      await t.pumpAndSettle();
    }

    await tap(find.text('Search'));
    final field = find.text('Artists, songs, or albums');
    await t.scrollUntilVisible(
      find.text('Night drive'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(field.hitTestable(), findsOneWidget);
    await tap(find.text('Night drive'));
    expect(find.text('Midnight City'), findsOneWidget);
    await tap(find.byTooltip('Clear search'));
    await tap(find.byTooltip('Remove VannDa'));
    expect(find.text('VannDa'), findsNothing);
    await t.enterText(find.byType(TextField), 'vannda');
    await t.pumpAndSettle();
    await tap(find.text('Songs'));
    expect(find.text('Time To Rise'), findsOneWidget);
    expect(find.text('SKULL the Album'), findsNothing);
    await tap(find.byTooltip('Save BURN'));
    expect(find.byTooltip('Unsave BURN'), findsOneWidget);
    await tap(find.text('BURN'));
    await tap(find.byTooltip('Clear search'));
    expect(find.text('BURN'), findsOneWidget);
    await tap(find.byTooltip('Back to browse'));
    await tap(find.text('Home'));
    expect(find.text('What’s your vibe today?'), findsOneWidget);
  });
}
