import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/auth_api.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/main.dart';

class _Api extends Fake implements AuthApi {
  int sent = 0;
  @override
  Future<void> startSignup(String email) async {
    expect(email, 'hello42@example.com');
    sent++;
  }

  @override
  Future<String> verifySignup(String email, String code) async {
    expect(code, '2468');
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
    required bool news,
    required bool sharing,
  }) async {
    expect(grant, 'verified');
    expect(name, 'Tol');
    expect(password, 'long enough');
    expect(news, isTrue);
    expect(sharing, isFalse);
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
      await enter('hello42@example.com');
      await tap('Next');
      expect(find.textContaining('*****42@example.com'), findsOneWidget);
      await tap('Resend code');
      expect(api.sent, 2);
      await enter('2468');
      await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
      await tester.pumpAndSettle();
      await enter('short');
      await tap('Next');
      expect(find.text('Use at least 9 characters.'), findsOneWidget);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isFalse,
      );
      await enter('long enough');
      await tap('Next');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Create Password'), findsOneWidget);
      await tap('Next');
      await enter('Tol');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final news = find.textContaining('Please send me');
      await tester.ensureVisible(news);
      await tester.pumpAndSettle();
      await tester.tap(news);
      await tester.pump();
      await tap('Create an Account');
      expect(find.text('Hello Tol'), findsOneWidget);
    });
  }
}
