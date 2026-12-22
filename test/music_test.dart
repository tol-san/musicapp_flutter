import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:musicapp_flutter/features/auth/data/user.dart';
import 'package:musicapp_flutter/features/auth/state/auth_controller.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';
import 'package:musicapp_flutter/features/music/studio_page.dart';

final class _File extends PlatformFile {
  @override
  String get name => 'Demo.MP3';
  @override
  Future<int> length() async => 3;
  @override
  Stream<Uint8List> readAsByteStream() =>
      Stream.value(Uint8List.fromList([1, 2, 3]));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Picker extends FilePickerPlatform {
  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _File();
}

class _Auth extends AuthController {
  @override
  Future<User?> build() async =>
      User(id: 1, email: 'demo@example.org', displayName: 'Jay');
}

void main() {
  test(
    'Upload recovery uses authenticated requests and guards failed deletion',
    () async {
      final requests = <RequestOptions>[];
      final api = Dio();
      api.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            handler.resolve(Response(requestOptions: request, statusCode: 204));
          },
        ),
      );
      final client = MusicApi(api, Dio());
      await client.cancelUpload('ticket');
      await client.retryTrack(5);
      await client.deleteFailedTrack(5);
      expect(requests.map((r) => '${r.method} ${r.path}'), [
        'DELETE /uploads/ticket',
        'POST /tracks/5/retry',
        'DELETE /tracks/5',
      ]);
      expect(requests.last.queryParameters['only_failed'], true);
    },
  );

  testWidgets('One tap uploads audio without a dialog or loading My tracks', (
    tester,
  ) async {
    final picker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _Picker();
    addTearDown(() => FilePickerPlatform.instance = picker);
    final api = Dio(BaseOptions(headers: {'Authorization': 'Bearer test'}));
    final storage = Dio();
    RequestOptions? put, registration, ticket;
    var reads = 0;
    storage.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          put = o;
          h.resolve(Response(requestOptions: o, statusCode: 200));
        },
      ),
    );
    api.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          Object data;
          switch (o.path) {
            case '/me/artist':
              data = {'name': 'Jay'};
            case '/me/tracks':
              reads++;
              data = [];
            case '/uploads':
              ticket = o;
              data = {
                'upload_id': 'ticket',
                'upload_url': 'https://storage.example.org/file',
                'headers': {'Content-Type': 'audio/mpeg', 'If-None-Match': '*'},
              };
            case '/tracks':
              registration = o;
              data = {};
            default:
              throw StateError(o.path);
          }
          h.resolve(Response(requestOptions: o, statusCode: 200, data: data));
        },
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_Auth.new),
          musicProvider.overrideWithValue(MusicApi(api, storage)),
        ],
        child: const MaterialApp(home: StudioPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose audio'));
    await tester.pumpAndSettle();
    expect(find.text('Upload music'), findsNothing);
    expect(find.text('Upload as Jay'), findsNothing);
    expect(find.text('Change audio'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.music_note_rounded), findsNothing);
    final filename = tester.widget<Text>(find.text('Demo.MP3'));
    expect(filename.style?.fontWeight, FontWeight.w400);
    expect(filename.style?.fontSize, 13);
    final upload = find.text('Upload');
    final colors = Theme.of(tester.element(upload)).colorScheme;
    expect(colors.primary, Colors.black);
    expect(colors.surface, Colors.white);
    expect(find.textContaining('By tapping Upload'), findsNothing);
    await tester.ensureVisible(upload);
    await tester.tap(upload);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(ticket!.data, {'content_type': 'audio/mpeg', 'size': 3});
    expect(put!.method, 'PUT');
    expect(put!.headers['Authorization'], isNull);
    expect(put!.headers['If-None-Match'], '*');
    expect(put!.headers['Content-Length'], 3);
    expect(put!.contentType, 'audio/mpeg');
    expect(await (put!.data as Stream<Uint8List>).single, [1, 2, 3]);
    expect(registration!.data, {
      'upload_id': 'ticket',
      'title': 'Demo',
      'rights_confirmed': true,
    });
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('My tracks'), findsNothing);
    expect(reads, 0);
  });
}
