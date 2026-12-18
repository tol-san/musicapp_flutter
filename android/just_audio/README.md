This is the Android portion of just_audio 0.10.6 (MIT, see LICENSE).
Flutter still registers the standard plugin. settings.gradle.kts points its
Android project here so playback and prefetch share the same Media3 cache.
Other platforms use the published package.

When upgrading just_audio, update the pin in pubspec.yaml and refresh the
Android sources from the matching release. Preserve the HLS factory in
AudioPlayer, the channel lifecycle in JustAudioPlugin and NoiseAudioCache.
