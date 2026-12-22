import 'package:flutter/foundation.dart' show ValueNotifier, Uint8List;
import 'package:flutter_test/flutter_test.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

class NewArtistApi extends Fake implements MusicApi {
  @override
  final artistPhoto = ValueNotifier<({String url, Uint8List? bytes})?>(null);
  @override
  final pendingArtistPhoto = ValueNotifier<Uint8List?>(null);
  @override
  Future<String?> artist() async => null;
}
