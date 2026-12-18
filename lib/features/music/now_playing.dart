part of 'home_page.dart';

// Shared by the two preview surfaces. No streaming or playback clock.
class _PreviewPlayer extends ChangeNotifier {
  int index = 0;
  int seconds = 144;
  bool playing = true, shuffle = false, repeat = false;
  final favorites = <int>{};
  _Entry get track => _songs[index];
  int get duration => const [204, 243, 209, 215][index];
  bool get liked => favorites.contains(index);
  void togglePlaying() {
    playing = !playing;
    notifyListeners();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  void toggleRepeat() {
    repeat = !repeat;
    notifyListeners();
  }

  void toggleLike() {
    if (!favorites.remove(index)) favorites.add(index);
    notifyListeners();
  }

  void seek(double value) {
    seconds = value.round();
    notifyListeners();
  }

  void select(int value) {
    index = value % _songs.length;
    seconds = 0;
    playing = true;
    notifyListeners();
  }

  void previous() => select(index - 1);
  void next() => select(
    index + 1 + (shuffle ? math.Random().nextInt(_songs.length - 1) : 0),
  );
}

String _time(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

class _NowPlaying extends StatelessWidget {
  const _NowPlaying(this.player);
  final _PreviewPlayer player;

  void showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (i, (art, title, artist)) in _songs.indexed)
              ListTile(
                leading: _Art(art, 44),
                title: Text(title),
                subtitle: Text(artist),
                selected: i == player.index,
                selectedColor: _purple,
                trailing: i == player.index
                    ? const Icon(Icons.graphic_eq_rounded)
                    : null,
                onTap: () {
                  player.select(i);
                  Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme
          .apply(fontFamily: 'Poppins', bodyColor: _ink, displayColor: _ink),
    ),
    child: Scaffold(
      backgroundColor: const Color(0xfff6fbfe),
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final bottom = MediaQuery.paddingOf(context).bottom;
            final height = math.max(490.0, box.maxHeight - bottom);
            final compact = height < 650;
            final header = compact ? 74.0 : 90.0;
            final panel = height - header;
            final diameter = math.min(
              420.0,
              math.min(box.maxWidth * .875, panel * .505),
            );
            return SingleChildScrollView(
              child: ListenableBuilder(
                listenable: player,
                builder: (context, _) {
                  final (art, title, artist) = player.track;
                  return Column(
                    children: [
                      SizedBox(
                        height: header,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Back',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 26,
                                  color: _ink,
                                ),
                              ),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontSize: compact ? 26 : 31,
                                          height: 1.25,
                                          fontWeight: _bold,
                                        ),
                                      ),
                                      Text(
                                        artist,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: player.liked ? 'Unlike' : 'Like',
                                onPressed: player.toggleLike,
                                icon: Icon(
                                  player.liked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: const Color(0xfff34150),
                                  size: 25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Container(
                        height: panel + bottom,
                        width: double.infinity,
                        padding: EdgeInsets.only(bottom: bottom),
                        decoration: BoxDecoration(
                          color: const Color(0xffad83ca),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(compact ? 42 : 60),
                          ),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Column(
                              children: [
                                const Spacer(flex: 4),
                                _Disc(art, diameter),
                                const Spacer(flex: 3),
                                _Timeline(player),
                                const Spacer(flex: 4),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: box.maxWidth < 350 ? 6 : 13,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _Control(
                                        'Repeat',
                                        Icons.repeat_rounded,
                                        player.toggleRepeat,
                                        active: player.repeat,
                                      ),
                                      _Control(
                                        'Previous',
                                        Icons.skip_previous_rounded,
                                        player.previous,
                                        size: 34,
                                      ),
                                      IconButton.filled(
                                        tooltip: player.playing
                                            ? 'Pause'
                                            : 'Play',
                                        onPressed: player.togglePlaying,
                                        style: IconButton.styleFrom(
                                          backgroundColor: _ink,
                                          foregroundColor: _white,
                                          fixedSize: Size.square(
                                            compact ? 62 : 74,
                                          ),
                                          padding: EdgeInsets.zero,
                                        ),
                                        iconSize: compact ? 38 : 46,
                                        icon: Icon(
                                          player.playing
                                              ? Icons.pause
                                              : Icons.play_arrow_rounded,
                                        ),
                                      ),
                                      _Control(
                                        'Next',
                                        Icons.skip_next_rounded,
                                        player.next,
                                        size: 34,
                                      ),
                                      _Control(
                                        'Shuffle',
                                        Icons.shuffle_rounded,
                                        player.toggleShuffle,
                                        active: player.shuffle,
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(flex: 7),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _Control(
                                        'Copy song details',
                                        Icons.share_outlined,
                                        () async {
                                          await Clipboard.setData(
                                            ClipboardData(
                                              text: '$title — $artist',
                                            ),
                                          );
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Song details copied',
                                                    ),
                                                  ),
                                                );
                                          }
                                        },
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            showModalBottomSheet<void>(
                                              context: context,
                                              showDragHandle: true,
                                              builder: (_) => SafeArea(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(
                                                    32,
                                                  ),
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        title,
                                                        style: const TextStyle(
                                                          fontWeight: _bold,
                                                          fontSize: 20,
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                        height: 12,
                                                      ),
                                                      const Text(
                                                        'Lyrics are unavailable for this preview.',
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                        style: TextButton.styleFrom(
                                          foregroundColor: _white,
                                          padding: EdgeInsets.zero,
                                        ),
                                        child: const Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.keyboard_arrow_up_rounded,
                                              size: 22,
                                            ),
                                            Text(
                                              'Lyrics',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: _bold,
                                                height: 1.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _Control(
                                        'Queue',
                                        Icons.queue_music_rounded,
                                        () => showQueue(context),
                                        size: 29,
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(flex: 2),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Disc extends StatelessWidget {
  const _Disc(this.art, this.size);
  final String art;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Color(0x660f0621),
          blurRadius: 16,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: ClipOval(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/home/$art.jpg',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.white24,
                  Colors.white24,
                  Colors.transparent,
                  Colors.transparent,
                ],
                stops: [0, .47, .47, .51, .51, 1],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.player);
  final _PreviewPlayer player;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 19),
    child: Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            trackShape: const RectangularSliderTrackShape(),
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 2,
              elevation: 0,
              pressedElevation: 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            padding: EdgeInsets.zero,
            activeColor: _white,
            inactiveColor: Colors.white54,
            value: player.seconds.toDouble(),
            max: player.duration.toDouble(),
            onChanged: player.seek,
            semanticFormatterCallback: (v) => _time(v.round()),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final time in [player.seconds, player.duration])
              Text(
                _time(time),
                style: const TextStyle(
                  fontSize: 12,
                  color: _white,
                  height: 1.3,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _Control extends StatelessWidget {
  const _Control(
    this.label,
    this.icon,
    this.action, {
    this.active = false,
    this.size = 26,
  });
  final String label;
  final IconData icon;
  final VoidCallback action;
  final bool active;
  final double size;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: action,
    iconSize: size,
    padding: EdgeInsets.zero,
    color: active ? _ink : _white,
    icon: Icon(icon),
  );
}
