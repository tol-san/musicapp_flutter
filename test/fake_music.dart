import 'package:flutter_test/flutter_test.dart';
import 'package:musicapp_flutter/features/music/music_api.dart';

class NewArtistApi extends Fake implements MusicApi {
  @override
  Future<String?> artist() async => null;
}
