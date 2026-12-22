import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/core/network/dio_client.dart';
import 'package:musicapp_flutter/core/storage/token_storage.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/features/auth/data/auth_api.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/main.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'fake_music.dart';

class _Storage implements TokenStorage {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String t) async {
    token = t;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

class _Api extends AuthApi {
  _Api() : super(Dio());
  Completer<void>? pendingSend;
  final user = User(id: 1, email: 'jay@example.org', displayName: 'Jay');
  @override
  Future<AuthResult> login(String email, String password) async {
    expect(email, user.email);
    expect(password, 'password ');
    return (token: 'session', user: user);
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    expect(email, user.email);
    await pendingSend?.future;
  }

  @override
  Future<String> verifyPasswordReset(String email, String code) async {
    expect(email, user.email);
    expect(code, '0123');
    return 'verified';
  }

  @override
  Future<AuthResult> resetPassword(
    String grant,
    String password,
    String confirmation,
  ) async {
    expect(grant, 'verified');
    expect(confirmation, password);
    return login(user.email, password);
  }

  @override
  Future<User> me() async => user;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
    await fonts.load();
  });
  for (final size in [
    const Size(375, 812),
    const Size(320, 568),
    const Size(1080 / 2.75, 2400 / 2.75),
  ]) {
    for (final reset in [false, true]) {
      testWidgets(
        reset
            ? 'Reset password with code at $size'
            : 'Login and restore session at $size',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          tester.view.devicePixelRatio = 1;
          tester.view.padding = FakeViewPadding(
            top: size.height > 700 ? 44 : 20,
            bottom: size.height > 700 ? 34 : 0,
          );
          addTearDown(tester.view.resetPadding);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          final storage = _Storage();
          final api = _Api();
          Widget app() => ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(
                () => AuthController(openCache: (_) => null),
              ),
              musicProvider.overrideWithValue(NewArtistApi()),
              tokenStorageProvider.overrideWithValue(storage),
              authApiProvider.overrideWithValue(api),
            ],
            child: const App(),
          );
          await tester.pumpWidget(app());
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(find.text('Log in'));
          await tester.pumpAndSettle();
          final loginRect = tester.getRect(
            find.widgetWithText(FilledButton, 'Log In'),
          );
          void checkFooter(String label) {
            expect(
              tester.getRect(find.widgetWithText(FilledButton, label)),
              loginRect,
            );
            final scroll = find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first;
            expect(
              tester.state<ScrollableState>(scroll).position.maxScrollExtent,
              0,
              reason: label,
            );
          }

          Future<void> checkKeyboard(String label) async {
            tester.view.viewInsets = const FakeViewPadding(bottom: 250);
            await tester.pumpAndSettle();
            final rect = tester.getRect(
              find.widgetWithText(FilledButton, label),
            );
            expect(rect.bottom, lessThanOrEqualTo(size.height - 250));
            expect(rect.top, greaterThan(0));
            tester.view.resetViewInsets();
            await tester.pumpAndSettle();
            checkFooter(label);
          }

          expect(
            size.height - loginRect.bottom - tester.view.padding.bottom,
            greaterThanOrEqualTo(size.height > 700 ? 100 : 80),
          );
          void checkError(Finder field, String message) {
            final gap =
                tester.getTopLeft(find.text(message)).dy -
                tester.getBottomLeft(field).dy;
            expect(gap, inInclusiveRange(0, 12), reason: message);
          }

          checkFooter('Log In');
          await checkKeyboard('Log In');
          await tester.tap(find.text('Log In'));
          await tester.pump();
          expect(find.text('Enter a valid email address.'), findsOneWidget);
          final fields = find.byType(TextField);
          checkError(fields.first, 'Enter a valid email address.');
          checkError(fields.last, 'Enter your password.');
          await tester.enterText(fields.first, ' jay@example.org ');
          await tester.pumpAndSettle();
          expect(find.text('Enter a valid email address.'), findsNothing);
          checkError(fields.last, 'Enter your password.');
          if (reset) {
            await tester.tap(find.text('Forgot password?'));
            await tester.pumpAndSettle();
            checkFooter('Send code');
            await checkKeyboard('Send code');
            await tester.enterText(fields.first, '');
            await tester.tap(find.text('Send code'));
            await tester.pumpAndSettle();
            checkError(fields.first, 'Enter a valid email address.');
            expect(
              find.text('We’ll send a verification code to your inbox.'),
              findsOneWidget,
            );
            checkFooter('Send code');
            await tester.enterText(fields.first, 'jay@example.org');
            final delayed = api.pendingSend = Completer<void>();
            await tester.tap(find.text('Send code'));
            await tester.pump();
            expect(find.text('Verify your email'), findsOneWidget);
            expect(find.text('Please wait…'), findsNothing);
            await tester.enterText(fields.first, '12');
            expect(
              tester.widget<TextField>(fields.first).controller!.text,
              '12',
            );
            api.pendingSend = null;
            delayed.completeError(
              DioException(
                requestOptions: RequestOptions(),
                response: Response(
                  requestOptions: RequestOptions(),
                  statusCode: 429,
                  headers: Headers.fromMap({
                    'retry-after': ['7'],
                  }),
                ),
              ),
            );
            await tester.pumpAndSettle();
            checkError(
              fields.first,
              'Too many requests. Please try again later.',
            );
            expect(find.text('Resend code in 7s'), findsOneWidget);
            await tester.pump(const Duration(seconds: 7));
            await tester.enterText(fields.first, '123');

            await tester.pumpAndSettle();
            checkFooter('Verify code');
            await checkKeyboard('Verify code');
            expect(find.text('Verify your email'), findsOneWidget);
            expect(find.text('jay@example.org'), findsOneWidget);
            await tester.tap(find.text('Change'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Send code'));
            await tester.pumpAndSettle();
            await tester.enterText(fields.first, '123');
            await tester.tap(find.text('Verify code'));
            await tester.pumpAndSettle();
            checkFooter('Verify code');
            checkError(fields.first, 'Enter the 4-digit code.');
            final countdown = find.textContaining('Resend code in');
            expect(
              tester
                  .widget<TextButton>(
                    find.ancestor(
                      of: countdown,
                      matching: find.byType(TextButton),
                    ),
                  )
                  .onPressed,
              isNull,
            );
            await tester.pump(const Duration(seconds: 30));
            await tester.tap(find.text('Resend code'));
            await tester.pumpAndSettle();
            expect(
              tester.widget<TextField>(fields.first).controller!.text,
              isEmpty,
            );
            expect(find.text('Resend code in 30s'), findsOneWidget);
            await tester.pump(const Duration(seconds: 5));
            await tester.pumpAndSettle();
            await tester.enterText(fields.first, '01 2345');
            await tester.tap(find.text('Verify code'));
            await tester.pumpAndSettle();
            checkFooter('Reset password');
            await checkKeyboard('Reset password');
            expect(find.text('Create new password'), findsOneWidget);
            expect(storage.token, isNull);
            await tester.enterText(fields.first, 'password ');
            await tester.enterText(fields.last, 'different');
            await tester.tap(find.text('Reset password'));
            await tester.pumpAndSettle();
            checkError(fields.last, 'Passwords do not match.');
            await tester.tap(find.byTooltip('Show confirmation'));
            await tester.pump();
            expect(tester.widget<TextField>(fields.last).obscureText, isFalse);
          }
          expect(
            tester.widget<TextField>(fields.at(reset ? 0 : 1)).obscureText,
            isTrue,
          );
          await tester.tap(find.byTooltip('Show password'));
          await tester.pump();
          expect(
            tester.widget<TextField>(fields.at(reset ? 0 : 1)).obscureText,
            isFalse,
          );
          await tester.enterText(fields.last, 'password ');
          await tester.tap(find.text(reset ? 'Reset password' : 'Log In'));
          await tester.pumpAndSettle();
          expect(storage.token, 'session');
          expect(find.text('Hello Jay'), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(app());
          await tester.pumpAndSettle();
          expect(find.text('Hello Jay'), findsOneWidget);
        },
      );
    }
  }
}
