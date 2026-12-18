import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/main.dart';
import 'package:musicapp_flutter/features/onboarding/ui/album_wall.dart';

class _SignedOut extends AuthController {
  final signIn = Completer<void>();

  @override
  Future<void> signInWithGoogle() => signIn.future;

  @override
  Future<User?> build() async => null;
}

void main() {
  testWidgets('Album wall scrolls, loops, and respects reduced motion', (
    tester,
  ) async {
    Widget wall(bool reduced) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: AlbumWall(),
      ),
    );
    await tester.pumpWidget(wall(false));
    final tile = find.byType(Image).first;
    final start = tester.getTopLeft(tile);
    await tester.pump(const Duration(seconds: 7));
    expect(tester.getTopLeft(tile).dy, lessThan(start.dy));
    await tester.pump(const Duration(seconds: 21));
    expect(tester.getTopLeft(tile), start);
    await tester.pumpWidget(wall(true));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.getTopLeft(tile), start);
  });

  for (final size in [const Size(375, 812), const Size(320, 568)]) {
    testWidgets('Direct sign-in and back navigation at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final auth = _SignedOut();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authControllerProvider.overrideWith(() => auth)],
          child: const App(),
        ),
      );
      // The album wall animates continuously, so wait only for routing.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AlbumWall), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
      expect(find.text('Next'), findsNothing);
      expect(find.text('Sign up free'), findsOneWidget);
      final label = find.text('Continue with Google');
      final before = tester.getRect(label);
      await tester.tap(label);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.getRect(label), before);
      expect(find.byIcon(Icons.g_mobiledata), findsOneWidget);
      expect(find.text('Sign up free'), findsOneWidget);
      auth.signIn.completeError(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.getRect(label), before);
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Sign up free'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
    });
  }
}
