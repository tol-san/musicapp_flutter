import 'dart:io';

class Env {
  // Android emulator reaches your machine at 10.0.2.2, iOS simulator at localhost.
  // For a real device, use your LAN IP or deployed URL (--dart-define=API_URL=...).
  static final apiUrl = const String.fromEnvironment('API_URL').isNotEmpty
      ? const String.fromEnvironment('API_URL')
      : (Platform.isAndroid ? 'http://10.0.2.2:8080' : 'http://localhost:8080');

  // The WEB client ID from Google Cloud (see gotchas below).
  static const googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID', 
        defaultValue: '707584665165-h6ieb9b5lrb0ap57pg0rkgvf94va49e3.apps.googleusercontent.com',);
}