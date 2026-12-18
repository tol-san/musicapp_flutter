# Noise 7 music demo

Run `flutter run` on Android with the existing API setting in
[env.dart](lib/core/config/env.dart). The API, upload storage and signed
media host must all be reachable from the phone.

1. Sign in with a verified account. If prompted, create an artist profile with a name and unique username.
2. Choose a short MP3, WAV, FLAC, M4A, AAC or Ogg file you have permission to upload. The maximum is 200 MiB and 15 minutes. The app checks size and extension. The server checks the audio and duration.
3. Edit the suggested title, confirm your rights and tap **Upload privately**. No album, description or artwork is required.
4. Wait for **My tracks** to show **ready**. The list refreshes every five seconds while processing. If registration fails, retry with the same ticket before starting over.
5. Close and reopen the app, then tap play. The player requests a signed HLS stream from the backend. It never plays the picked file directly. Closing the player stops playback.

## Local backend over Android USB

Follow [the backend setup](../musicapp-backend/MUSIC_API.md) to start the database, Redis, object storage, API, worker and media server. For this workspace's local ports, run these commands in the Flutter directory with a single Android device connected.

```sh
adb reverse tcp:8080 tcp:8080
adb reverse tcp:9000 tcp:9000
adb reverse tcp:9081 tcp:9081
flutter run --dart-define=API_URL=http://127.0.0.1:8080
```

The forwards preserve the original signed storage and media URLs. Use debug mode for local HTTP. A track stuck in processing needs a running worker with FFmpeg. If it becomes ready but won't play, check media signing and media server connectivity.

Run `flutter test` for the simulated upload flow and authentication checks. Live playback requires the services above and a verified account.
