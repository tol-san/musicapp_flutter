class Env {
  static const apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://n7.santol.me',
  );

  // The WEB client ID from Google Cloud (see gotchas below).
  static const googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID', 
        defaultValue: '707584665165-h6ieb9b5lrb0ap57pg0rkgvf94va49e3.apps.googleusercontent.com',);
}
