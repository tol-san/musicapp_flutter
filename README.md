# Noise 7 music demo

Run `flutter run` on Android with the existing API setting in
[env.dart](lib/core/config/env.dart). The API, upload storage and signed
media host must all be reachable from the phone.

1. Sign in with a verified account. If prompted, create an artist profile with a name and unique username.
2. Choose a short MP3, WAV, FLAC, M4A, AAC or Ogg file you have permission to upload. The maximum is 200 MiB and 15 minutes. The app checks size and extension. The server checks the audio and duration.
3. Edit the suggested title, tap **Upload** to confirm you have permission and start the transfer. To replace a file, tap × and choose another.
4. New tracks remain private until published separately after processing. If registration fails, retry with the same ticket before starting over.

## Creator Studio

Tap your avatar on Home. Use a backend running [migration 16 and the Studio routes](../musicapp-backend/MUSIC_API.md#creator-management). A verified account without an artist profile starts with profile creation.

- **Music** opens the uploader. Switch to Tracks to preview ready songs, edit metadata, assign an album, replace artwork, retry processing, publish, schedule or delete. Uploads continue across Studio tabs. A preview pauses listener playback and does not report a play.
- **Overview** shows 7, 30 or 90 days of plays and distinct listeners. Likes and followers are current totals. Open a ranked song for management.
- **Audience** compares the selected period with the preceding one. Tap or drag over the chart for individual 24-hour buckets. Net likes and follows start when migration 16 is applied. The globe on Home lets listeners optionally share a two-letter country code with future plays or turn sharing off. No GPS permission is required. Only countries with at least five distinct listeners appear.
- **Releases** manages albums, dates, covers and ordering. Add singles or move songs via Edit track. Scheduling uses device-local time and sends UTC to the server. A display date alone never publishes music. The server checks pending releases every 15 seconds.
- **Profile** edits your public artist name, handle, bio and image. Use JPEG or PNG files up to 5 MiB.

Run `flutter test test/studio_test.dart test/music_test.dart` to check Studio navigation, request payloads and uploads.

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

## Timed lyrics

Open Creator Studio → Music → Tracks → a track → Edit lyrics. Paste plain text or add one timestamp at the beginning of each line, then save.

```text
[00:03.50] First line
[00:07.125] Second line
[00:10.00]
[00:15.20] Next verse
```

The empty timed line marks an instrumental break. Open Lyrics in Now Playing and tap the card for the full reader. Both views follow the audio position, including seeks. Dragging through the full reader temporarily suspends automatic scrolling. It resumes four seconds after scrolling stops. Plain lyrics remain manually scrollable. The app does not infer timing from audio.
