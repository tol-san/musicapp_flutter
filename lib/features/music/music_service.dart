part of 'home_page.dart';

MusicService? musicService;

Future<void> initializeMusicService() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  musicService = await media.AudioService.init(
    builder: MusicService.new,
    cacheManager: coverCache,
    config: const media.AudioServiceConfig(
      androidNotificationChannelId: 'com.example.musicapp_flutter.playback',
      androidNotificationChannelName: 'Music playback',
      androidNotificationIcon: 'drawable/ic_music',
      androidStopForegroundOnPause: false,
      androidResumeOnClick: false,
    ),
  );
}

// Follow the queue controller, since it swaps native players during crossfades.
class MusicService extends media.BaseAudioHandler {
  _Player? _player;

  void _attach(_Player player) {
    if (_player == player) return;
    _player?.stopPlayback();
    _player = player;
    player.addListener(_publish);
  }

  void _detach(_Player player) {
    if (_player != player) return;
    player.removeListener(_publish);
    _player = null;
    mediaItem.add(null);
    playbackState.add(media.PlaybackState());
  }

  void _publish() => _sync(_player!);

  void _sync(_Player player) {
    if (_player != player) return;
    if (!player.loaded && !player.busy) {
      _detach(player);
      return;
    }
    // Keep the current song visible while a replacement is being prepared.
    if (player.loaded &&
        mediaItem.value?.id != player.tracks[player.index].id.toString()) {
      final (art, title, artist) = player.track;
      final track = player.tracks[player.index];
      mediaItem.add(
        media.MediaItem(
          id: track.id.toString(),
          title: title,
          artist: artist,
          artUri: art.startsWith('https://') || art.startsWith('http://')
              ? Uri.tryParse(art)
              : null,
          duration: track.seconds == null
              ? player.audio?.duration
              : Duration(seconds: track.seconds!),
        ),
      );
    }
    if (mediaItem.value == null) return;
    playbackState.add(
      media.PlaybackState(
        controls: [
          media.MediaControl.skipToPrevious,
          player.playing ? media.MediaControl.pause : media.MediaControl.play,
          media.MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {media.MediaAction.seek},
        // Keep play/pause visible while Android waits for a seek or skip.
        processingState: media.AudioProcessingState.ready,
        speed: player.busy ? 0.0 : 1.0,
        playing: player.playing,
        updatePosition: Duration(
          milliseconds: (player.progress.value * 1000).round(),
        ),
      ),
    );
  }

  @override
  Future<void> play() async {
    if (_player?.playing == false) _player!.togglePlaying();
  }

  @override
  Future<void> pause() async {
    if (_player?.playing == true) _player!.togglePlaying();
  }

  @override
  Future<void> skipToNext() async => _player?.next();

  @override
  Future<void> skipToPrevious() async => _player?.previous();

  @override
  Future<void> seek(Duration position) async {
    final player = _player;
    if (player == null) return;
    await player.seek(
      (position.inMilliseconds / 1000).clamp(0, player.duration).toDouble(),
    );
  }

  @override
  Future<void> stop() async => _player?.stopPlayback();

  @override
  Future<void> onTaskRemoved() => stop();
}
