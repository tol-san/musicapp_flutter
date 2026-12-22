import 'dart:io';

import 'package:flutter/services.dart';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/auth_api.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'listener_test.dart' show Engine;

class _Account extends AuthController {
  @override
  Future<User?> build() async => User(
    id: 1,
    email: 'jay@example.com',
    displayName: 'Jay',
    bio: 'My music',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Listener photo upload and removal only use the account endpoint',
    () async {
      final directory = await Directory.systemTemp.createTemp('listener-test-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await directory.delete(recursive: true);
      });
      final dio = Dio();
      final requests = <String>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            requests.add('${r.method} ${r.path}');
            if (r.method == 'PUT') {
              expect(r.data, [1, 2, 3]);
              expect(r.contentType, 'application/octet-stream');
            }
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {
                  'avatar_url': r.method == 'PUT'
                      ? 'https://media.example/avatar.jpg'
                      : null,
                },
              ),
            );
          },
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith(_Account.new),
          authApiProvider.overrideWithValue(AuthApi(dio)),
        ],
      );
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);
      final controller = container.read(authControllerProvider.notifier);
      await controller.avatar(Uint8List.fromList([1, 2, 3]));
      expect(
        container.read(authControllerProvider).value?.avatarUrl,
        'https://media.example/avatar.jpg',
      );
      await controller.avatar(null);
      final user = container.read(authControllerProvider).value!;
      expect(user.avatarUrl, isNull);
      expect(user.bio, 'My music');
      expect(requests, ['PUT /me/avatar', 'DELETE /me/avatar']);
    },
  );

  testWidgets('Listener profile edits update Home and keep Studio separate', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final dio = Dio();
    final song = {
      'id': 7,
      'title': 'Summer',
      'status': 'ready',
      'visibility': 'public',
      'artists': 'Maya',
    };
    final paths = <String>[];
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) {
          paths.add(r.path);
          final data = switch (r.path) {
            '/tracks' || '/me/recently-played' => [song],
            '/albums' => [],
            '/home' => {'sections': []},
            '/me/playlists' => [
              {'id': 12, 'name': 'Evening mix', 'is_public': false},
            ],
            '/playlists/12' => {
              'tracks': [song],
            },
            '/me/following' => [
              {'id': 2, 'name': 'Maya'},
            ],
            '/me' => {'id': 1, 'email': 'jay@example.com', ...r.data as Json},
            '/me/avatar' => {
              'avatar_url': r.method == 'PUT'
                  ? 'https://example.org/a.jpg'
                  : null,
            },
            _ => throw StateError(r.path),
          };
          h.resolve(Response(requestOptions: r, data: data, statusCode: 200));
        },
      ),
    );
    final api = MusicApi(dio, Dio());
    final audio = Engine();
    var studio = false;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_Account.new),
          authApiProvider.overrideWithValue(AuthApi(dio)),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (_, ref, _) => HomePage(
              api: api,
              audio: audio,
              listener: ref.watch(authControllerProvider).value,
              onProfile: () {
                studio = true;
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Your profile'));
    await t.pumpAndSettle();
    expect(find.text('My music'), findsOneWidget);
    expect(find.text('Following · 1'), findsOneWidget);
    expect(studio, false);
    await t.tap(find.text('Edit profile'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '  Lina ');
    await t.enterText(find.byType(TextField).last, 'My new bio');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Lina'), findsOneWidget);
    expect(find.text('My new bio'), findsOneWidget);
    await t.ensureVisible(find.text('Evening mix'));
    await t.pumpAndSettle();
    await t.tap(find.text('Evening mix'));
    await t.pumpAndSettle();
    expect(paths, contains('/playlists/12'));
    await t.tap(find.byTooltip('Back to browse'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Creator Studio'));
    await t.pumpAndSettle();
    await t.tap(find.text('Creator Studio'));
    await t.pumpAndSettle();
    expect(studio, true);
    expect(find.text('Hello Lina'), findsOneWidget);
    expect(paths, isNot(contains('/me/artist')));
    expect(t.takeException(), isNull);
  });
}
