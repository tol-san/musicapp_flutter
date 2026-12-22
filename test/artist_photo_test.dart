import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/core/storage/session_cache.dart';
import 'package:musicapp_flutter/features/music/artist_photo.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

class _Session extends Fake implements SessionCache {
  final values = <String, Object>{};

  @override
  Future<T?> read<T>(String name, T Function(dynamic) decode) async =>
      values.containsKey(name) ? decode(values[name]) : null;

  @override
  Future<void> write(String name, Object data, Duration ttl) async {
    values[name] = data;
  }

  @override
  Future<void> remove(String name) async {
    values.remove(name);
  }
}

void main() {
  test(
    'reopening offline keeps the photo until the server removes it',
    () async {
      final cache = _Session();
      final dio = Dio();
      String? url = 'https://media.example/saved.jpg';
      var offline = false;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (r, h) {
            if (offline) {
              h.reject(DioException(requestOptions: r));
            } else {
              h.resolve(
                Response(
                  requestOptions: r,
                  data: <String, dynamic>{'name': 'Jay', 'image_url': url},
                ),
              );
            }
          },
        ),
      );
      MusicApi reopen() => MusicApi(dio, Dio(), cache: cache);
      await reopen().artist();
      offline = true;
      final restarted = reopen();
      await expectLater(restarted.artist(), throwsA(isA<DioException>()));
      expect(restarted.artistPhoto.value?.url, url);
      offline = false;
      url = null;
      await restarted.artist();
      expect(restarted.artistPhoto.value, isNull);
      offline = true;
      final cleared = reopen();
      await expectLater(cleared.artist(), throwsA(isA<DioException>()));
      expect(cleared.artistPhoto.value, isNull);
    },
  );

  testWidgets('both avatar sizes update on success and ignore an older read', (
    t,
  ) async {
    final dio = Dio();
    final api = MusicApi(dio, Dio());
    final pending = Completer<void>();
    late RequestOptions sent;
    const url = 'https://media.example/artwork/new.jpg';
    var fail = false;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) async {
          if (r.method == 'GET') {
            await pending.future;
            h.resolve(
              Response(
                requestOptions: r,
                data: <String, dynamic>{
                  'name': 'Jay',
                  'image_url': 'https://media.example/old.jpg',
                },
              ),
            );
            return;
          }
          sent = r;
          if (fail) {
            h.reject(DioException(requestOptions: r));
            return;
          }
          h.resolve(
            Response(
              requestOptions: r,
              data: <String, dynamic>{'image_url': url},
            ),
          );
        },
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        home: Row(
          children: [ArtistPhoto(api, size: 36), ArtistPhoto(api, size: 84)],
        ),
      ),
    );
    final read = api.artist();
    await t.pump();
    expect(find.byIcon(Icons.person_outline), findsNWidgets(2));
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    final upload = api.artwork(png);
    await t.pumpAndSettle();
    await upload;
    expect(sent.path, "/me/artist/image");
    expect(sent.method, "PUT");
    await t.pump();
    expect(find.byType(Image), findsNWidgets(2));
    expect(api.artistPhoto.value?.url, url);
    pending.complete();
    await t.pumpAndSettle();
    await read;
    fail = true;
    final failure = expectLater(
      api.artwork(Uint8List(3)),
      throwsA(isA<DioException>()),
    );
    await t.pumpAndSettle();
    await failure;
    await t.pump();
    expect(api.artistPhoto.value?.bytes, same(png));
    expect(find.byType(Image), findsNWidgets(2));
  });

  test('restores the saved photo URL on a fresh session', () async {
    final dio = Dio();
    const url = 'https://media.example/artwork/saved.jpg';
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (r, h) {
          expect(r.path, '/me/artist');
          h.resolve(
            Response(
              requestOptions: r,
              data: <String, dynamic>{
                'name': 'Jay',
                'username': 'jay',
                'image_url': url,
              },
            ),
          );
        },
      ),
    );
    final api = MusicApi(dio, Dio());
    await api.artist();
    expect(api.artistPhoto.value?.url, url);
    expect((await api.profile()).image, url);
  });
}
