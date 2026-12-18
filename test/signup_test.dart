import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/auth_api.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/main.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'fake_music.dart';

class _Api extends Fake implements AuthApi {
  int sent = 0;
  final sending = Completer<void>();
  final verifying = Completer<void>();
  @override
  Future<void> startSignup(String email) async {
    expect(email, 'hello42@example.com');
    sent++;
    await sending.future;
  }

  @override
  Future<String> verifySignup(String email, String code) async {
    expect(code, '2468');
    await verifying.future;
    return 'verified';
  }
}

class _Auth extends AuthController {
  @override
  Future<User?> build() async => null;
  @override
  Future<void> createAccount({
    required String grant,
    required String password,
    required String name,
  }) async {
    expect(grant, 'verified');
    expect(name, 'Tol');
    expect(password, '12345678');
    state = AsyncData(
      User(id: 1, email: 'hello42@example.com', displayName: name),
    );
  }
}

void main() {
  for (final size in [const Size(375, 812), const Size(320, 568)]) {
    testWidgets('Signup at $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _Api();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            musicProvider.overrideWithValue(NewArtistApi()),
            authApiProvider.overrideWithValue(api),
            authControllerProvider.overrideWith(_Auth.new),
          ],
          child: const App(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      Future<void> enter(String value) =>
          tester.enterText(find.byType(TextField), value);
      await tap('Sign up free');
      await tap('Next');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      Future<void> checkPending(String label, Completer<void> request) async {
        final button = find.widgetWithText(FilledButton, label);
        await tester.tap(button);
        await tester.pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        request.complete();
        await tester.pumpAndSettle();
      }

      await enter('hello42@example.com');
      await checkPending('Next', api.sending);
      expect(find.textContaining('*****42@example.com'), findsOneWidget);
      await tap('Resend code');
      expect(api.sent, 2);
      await enter('2468');
      await checkPending('Verify code', api.verifying);
      await enter('1234567');
      await tap('Next');
      expect(find.text('Use at least 8 characters.'), findsOneWidget);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isFalse,
      );
      await enter('12345678');
      await tap('Next');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Create Password'), findsOneWidget);
      await tap('Next');
      await enter('Tol');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Terms of Use'), findsNothing);
      expect(find.text('Privacy Policy'), findsNothing);
      expect(find.textContaining('Noise 7'), findsNothing);
      await tap('Create an Account');
      expect(find.text('Hello Tol'), findsOneWidget);
    });
  }
}
