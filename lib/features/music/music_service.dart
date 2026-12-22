part of 'home_page.dart';

MusicService? musicService;

Future<void> initializeMusicService() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final defaultArt = await prepareDefaultArtwork();
  musicService = await media.AudioService.init(
    builder: () => MusicService(defaultArt: defaultArt),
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

// audio_service needs a file URI. Keep the default outside the evictable
// download cache and make it available before the first media session update.
Future<Uri?> prepareDefaultArtwork({Directory? directory}) async {
  try {
    final folder = directory ?? await getApplicationSupportDirectory();
    final file = File('${folder.path}/noise7-vinyl.jpg');
    final bytes = await rootBundle.load('assets/images/home/vinyl.jpg');
    if (!await file.exists() || await file.length() != bytes.lengthInBytes) {
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    }
    return file.uri;
  } catch (error) {
    debugPrint('Could not prepare default media artwork: $error');
    return null;
  }
}

// Follow the queue controller, since it swaps native players during crossfades.
class MusicService extends media.BaseAudioHandler {
  MusicService({required this.defaultArt, this.loadArtwork = _loadArtwork});

  final Uri? defaultArt;
  final Future<Uri> Function(String) loadArtwork;
  _Player? _player;

  static Future<Uri> _loadArtwork(String url) async =>
      (await coverCache.getSingleFile(url)).uri;

  Future<void> _publishArtwork(media.MediaItem item, String url) async {
    try {
      final uri = await loadArtwork(url);
      // A slow download must never replace a newer song's artwork.
      if (identical(mediaItem.value, item)) {
        mediaItem.add(item.copyWith(artUri: uri));
      }
    } catch (_) {
      // Playback and controls remain usable if the cache is unavailable.
    }
  }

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
      final (_, title, artist) = player.track;
      final track = player.tracks[player.index];
      final item = media.MediaItem(
        id: track.id.toString(),
        title: title,
        artist: artist,
        artUri: defaultArt,
        duration: track.seconds == null
            ? player.audio?.duration
            : Duration(seconds: track.seconds!),
      );
      mediaItem.add(item);
      final url = track.cover?.trim() ?? '';
      if (url.startsWith('https://') || url.startsWith('http://')) {
        unawaited(_publishArtwork(item, url));
      }
    }
    if (mediaItem.value == null) return;
    playbackState.add(
      media.PlaybackState(
        controls: [
          media.MediaControl.skipToPrevious,
          player.playing ? media.MediaControl.pause : media.MediaControl.play,
          media.MediaControl.skipToNext,
          media.MediaControl.custom(
            name: 'shuffle',
            label: player.shuffle ? 'Turn off shuffle' : 'Shuffle',
            androidIcon: player.shuffle
                ? 'drawable/ic_music_shuffle_on'
                : 'drawable/ic_music_shuffle',
          ),
          media.MediaControl.custom(
            name: 'favorite',
            label: player.liked
                ? 'Remove from liked songs'
                : 'Add to liked songs',
            androidIcon: player.liked
                ? 'drawable/ic_music_saved'
                : 'drawable/ic_music_add',
          ),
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
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    final player = _player;
    if (player == null) return;
    switch (name) {
      case 'shuffle':
        player.toggleShuffle();
      case 'favorite':
        await player.toggleLike();
    }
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
