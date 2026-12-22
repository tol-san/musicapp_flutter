import 'dart:typed_data';

import 'package:musicapp_flutter/core/storage/session_cache.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/data/auth_api.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musicapp_flutter/core/network/dio_client.dart';
import 'package:musicapp_flutter/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/music/home_page.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

import 'listener_test.dart' show Engine;

class Memory extends Fake implements TokenStorage {
  String value = 'first';
  @override
  Future<String?> read() async => value;
}

class MockAdapter implements HttpClientAdapter {
  final Memory m;
  final bool switchAccount;
  MockAdapter(this.m, {this.switchAccount = true});
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    expect(o.headers['Authorization'], 'Bearer first');
    if (switchAccount) m.value = 'second';
    return ResponseBody.fromString('{}', 401);
  }

  @override
  void close({bool force = false}) {}
}

class _Cache extends Fake implements SessionCache {
  final data = <String, Object>{};
  @override
  Future<T?> read<T>(String name, T Function(dynamic) decode) async =>
      data.containsKey(name) ? decode(data[name]) : null;
  @override
  Future<void> remove(String name) async {
    data.remove(name);
  }

  @override
  Future<void> write(String name, Object value, Duration ttl) async {
    data[name] = value;
  }
}

class _ResumeEngine extends Engine {
  Duration? initial;
  @override
  Future<Duration?> setUrl(
    String url, {
    Map<String, String>? headers,
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    initial = initialPosition;
    return super.setUrl(url, initialPosition: initialPosition);
  }
}

void main() {
  test('multiple current 401 responses trigger one logout', () async {
    final memory = Memory();
    final c = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(memory)],
    );
    addTearDown(c.dispose);
    var count = 0;
    c.read(unauthorizedCallbackProvider.notifier).state = () {
      count++;
    };
    final d = c.read(dioProvider)
      ..httpClientAdapter = MockAdapter(memory, switchAccount: false);
    await Future.wait([
      for (final path in ['/me', '/home', '/auth/login'])
        expectLater(d.get(path), throwsA(isA<DioException>())),
    ]);
    expect(count, 1);
  });
  test('offline startup reads a session-scoped fallback without clearing the token', () async {
    final memory = Memory();
    final cache = _Cache()
      ..data['profile-offline'] = {'id': 4, 'email': 'demo@example.org'};
    final d = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) => h.reject(
            DioException(
              requestOptions: r,
              type: DioExceptionType.connectionError,
            ),
          ),
        ),
      );
    final c = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(memory),
        authApiProvider.overrideWithValue(AuthApi(d)),
        authControllerProvider.overrideWith(
          () => AuthController(openCache: (_) => cache),
        ),
      ],
    );
    addTearDown(c.dispose);
    expect((await c.read(authControllerProvider.future))?.id, 4);
    expect(memory.value, 'first');
  });
  test('plays retry temporary failures once and invalidate cached Home after acceptance', () async {
    var attempts = 0;
    final cache = _Cache()..data['home'] = {};
    final d = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            expect(r.path, '/plays');
            expect(r.data['track_id'], 7);
            attempts++;
            if (attempts == 1) {
              h.reject(
                DioException(
                  requestOptions: r,
                  type: DioExceptionType.connectionTimeout,
                ),
              );
              return;
            }
            h.resolve(
              Response(
                requestOptions: r,
                statusCode: 200,
                data: {'counted': true},
              ),
            );
          },
        ),
      );
    final api = MusicApi(d, Dio(), cache: cache);
    addTearDown(api.close);
    await api.submitPlay(7, 30);
    expect(cache.data.containsKey('home'), isTrue);
    api.close();
    final reopened = MusicApi(d, Dio(), cache: cache);
    addTearDown(reopened.close);
    await reopened.restorePlays();
    await reopened.retryPlays();
    expect(cache.data.containsKey('pending-plays'), isFalse);
    expect(attempts, 2);
    expect(cache.data.containsKey('home'), isFalse);
  });
  test('permanent play rejection is not retried', () async {
    var attempts = 0;
    final d = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            attempts++;
            h.reject(
              DioException(
                requestOptions: r,
                response: Response(requestOptions: r, statusCode: 404),
                type: DioExceptionType.badResponse,
              ),
            );
          },
        ),
      );
    final api = MusicApi(d, Dio());
    addTearDown(api.close);
    await api.submitPlay(7, 30);
    await api.retryPlays();
    expect(attempts, 1);
  });
  testWidgets(
    'playback restores paused outside the first page and resumes at the saved position',
    (t) async {
      final engine = _ResumeEngine();
      Json song(int id) => {
        'id': id,
        'title': 'Music $id',
        'visibility': 'public',
        'status': 'ready',
        'duration_sec': 180,
      };
      final saves = <Json>[];
      int authorizations = 0;
      final d = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (r, h) {
              if (r.method == 'PUT') {
                saves.add(r.data);
                h.resolve(Response(requestOptions: r, statusCode: 204));
                return;
              }
              final data = switch (r.path) {
                '/tracks' => [song(1)],
                '/home' => {'sections': []},
                '/me/playback' => {
                  'track_id': 2,
                  'track': song(2),
                  'position_ms': 12345,
                  'repeat_mode': 'one',
                  'shuffle_enabled': false,
                },
                '/tracks/2/stream' => {
                  'url': 'https://media.example/${++authorizations}.m3u8',
                  'expires_at': DateTime.now()
                      .add(Duration(seconds: authorizations == 1 ? 5 : 1800))
                      .toIso8601String(),
                },
                _ => [],
              };
              h.resolve(
                Response(requestOptions: r, statusCode: 200, data: data),
              );
            },
          ),
        );
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(
            api: MusicApi(d, Dio()),
            listener: User(id: 4, email: 'demo@example.org'),
            audio: engine,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Music 2'), findsOneWidget);
      expect(engine.source, isNull);
      await t.tap(find.byIcon(Icons.play_circle_fill_rounded).last);
      await t.pumpAndSettle();
      expect(engine.initial, const Duration(milliseconds: 12345));
      engine.ticks.add(const Duration(seconds: 30));
      await t.pump(const Duration(milliseconds: 100));
      await t.pump(const Duration(milliseconds: 100));
      expect(saves, isNotEmpty);
      expect(saves.last['track_id'], 2);
      expect(saves.last['position_ms'], 30000);
      expect(saves.last['repeat_mode'], 'one');
      await t.tap(find.byTooltip('Pause').last);
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.play_circle_fill_rounded).last);
      await t.pumpAndSettle();
      expect(authorizations, 2);
      expect(engine.source, 'https://media.example/2.m3u8');
      expect(engine.initial, const Duration(seconds: 30));
      await t.pumpWidget(const SizedBox());
    },
  );

  test('late 401 is ignored after account change', () async {
    final m = Memory();
    final c = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(m)],
    );
    addTearDown(c.dispose);
    String? active;
    c.read(unauthorizedCallbackProvider.notifier).state = () {
      active = m.value;
    };
    final d = c.read(dioProvider)..httpClientAdapter = MockAdapter(m);
    await expectLater(d.get('/me'), throwsA(isA<DioException>()));
    expect(active, isNull);
  });
  testWidgets(
    'Home keeps a song outside page one and Search queries the live API',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final d = Dio();
      final requests = <String>[];
      Json song(int id) => {
        'id': id,
        'title': 'AuditSong$id',
        'status': 'ready',
        'visibility': 'public',
        'duration_sec': 180,
        'artists': 'Demo',
      };
      d.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            requests.add(r.uri.toString());
            final data = switch (r.path) {
              '/search' => {
                'tracks': [song(42)],
                'artists': [],
                'albums': [],
              },
              '/tracks' when r.queryParameters['offset'] == 100 => [
                song(101),
                song(102),
              ],
              '/tracks' => List.generate(100, (i) => song(i + 1)),
              '/home' => {
                'sections': [
                  {
                    'type': 'tracks',
                    'key': 'recently_played',
                    'items': [song(101)],
                  },
                ],
              },
              _ => [],
            };
            h.resolve(Response(requestOptions: r, data: data, statusCode: 200));
          },
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          home: HomePage(api: MusicApi(d, Dio()), audio: Engine()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('AuditSong1'), findsWidgets);
      expect(find.text('Recently Played'), findsOneWidget);
      expect(find.text('AuditSong101'), findsOneWidget);
      expect(requests.any((e) => e.startsWith('/home')), isTrue);
      expect(find.text('AuditSong99'), findsNothing);
      await t.scrollUntilVisible(
        find.text('AuditSong102'),
        800,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(
        requests.where(
          (r) => r.startsWith('/tracks?') && r.contains('offset=100'),
        ),
        hasLength(1),
      );
      expect(find.text('AuditSong101'), findsOneWidget);
      await t.tap(find.text('Search'));
      await t.pumpAndSettle();
      await t.tap(find.text('Artists, songs, or albums'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'AuditSong');
      await t.pump(const Duration(milliseconds: 200));
      await t.enterText(find.byType(TextField), 'AuditSong42');
      await t.pump(const Duration(milliseconds: 360));
      await t.pumpAndSettle();
      expect(requests.where((e) => e.contains('/search')), hasLength(1));
      expect(Uri.parse(requests.last).queryParameters, {
        'q': 'AuditSong42',
        'limit': '20',
        'offset': '0',
      });
      expect(find.widgetWithText(ListTile, 'AuditSong42'), findsOneWidget);
      await t.tap(find.byTooltip('Save AuditSong42'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Unsave AuditSong42'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
}
