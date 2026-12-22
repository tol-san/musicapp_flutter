part of 'home_page.dart';

const _queueSurface = Color(0xff1f1f21);
const _queueAccent = Color(0xff68dfa3);

void _showQueue(BuildContext context, _Player player) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: .69),
    builder: (_) => Theme(data: _musicTheme, child: _Queue(player)),
  );
}

class _Queue extends StatefulWidget {
  const _Queue(this.player);
  final _Player player;
  @override
  State<_Queue> createState() => _QueueState();
}

class _QueueState extends State<_Queue> {
  final sheet = DraggableScrollableController();
  bool editing = false;
  _Player get player => widget.player;

  @override
  void dispose() {
    sheet.dispose();
    super.dispose();
  }

  Future<void> options(bool mix) => _queueOptions(context, player, mix);

  Widget header(double height, double initial, double minimum) {
    final source = player.collectionTitle ?? player.track.$3;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (event) {
        sheet.jumpTo(
          (sheet.size - event.delta.dy / height).clamp(
            math.min(1.0, minimum + .001),
            1.0,
          ),
        );
      },
      onVerticalDragEnd: (event) {
        final velocity = event.primaryVelocity ?? 0;
        if (sheet.size < initial - .09 ||
            (velocity > 700 && sheet.size <= initial + .02)) {
          Navigator.pop(context);
          return;
        }
        final expand =
            velocity < -350 ||
            (velocity < 350 && sheet.size > (1 + initial) / 2);
        sheet.animateTo(
          expand ? 1 : initial,
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOutCubic,
        );
      },
      child: Column(
        children: [
          Tooltip(
            message: 'Close queue',
            child: InkWell(
              onTap: () => Navigator.pop(context),
              child: SizedBox(
                width: 96,
                height: 25,
                child: Center(
                  child: Container(
                    height: 5,
                    width: 40,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: _inset,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Queue',
                        style: TextStyle(
                          fontSize: 23,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        source.isEmpty ? 'Now playing' : 'Playing $source',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                      const _QueueOutput(),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff363638),
                    foregroundColor: _white,
                    minimumSize: const Size(58, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => setState(() => editing = !editing),
                  child: Text(
                    editing ? 'Done' : 'Edit',
                    style: const TextStyle(fontWeight: _bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget row(int i, int position, double size) {
    final (art, title, artist) = player.queue[i];
    final current = position == 0;
    return Material(
      key: ValueKey(i),
      color: _queueSurface,
      child: InkWell(
        onTap: player.busy ? null : () => player.playOrPause(i),
        child: Padding(
          padding: const EdgeInsets.only(left: 18, right: 10),
          child: Row(
            children: [
              if (editing && !current)
                IconButton(
                  tooltip: 'Remove $title',
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  onPressed: player.busy
                      ? null
                      : () => player.editQueue(position, null),
                ),
              _Art(art, size),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (current && player.playing)
                          const Padding(
                            padding: EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.graphic_eq_rounded,
                              size: 16,
                              color: _queueAccent,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: current ? _queueAccent : _white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (artist.isNotEmpty)
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (current)
                IconButton.filled(
                  tooltip: player.playing
                      ? 'Pause current song'
                      : 'Play current song',
                  style: IconButton.styleFrom(
                    backgroundColor: _white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.square(36),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(
                    player.playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 22,
                  ),
                  onPressed: player.togglePlaying,
                )
              else
                ReorderableDragStartListener(
                  index: position - 1,
                  enabled: !player.busy,
                  child: Semantics(
                    label: 'Reorder $title',
                    child: const SizedBox.square(
                      dimension: 48,
                      child: Icon(Icons.drag_handle_rounded, size: 23),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget action(String label, IconData icon, bool active, VoidCallback tap) {
    final color = active ? _queueAccent : _white;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Semantics(
          selected: active,
          button: true,
          child: Material(
            color: active ? const Color(0xff264337) : const Color(0xff343436),
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: tap,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 26, color: color),
                  const SizedBox(height: 4),
                  FittedBox(
                    child: Text(
                      label,
                      style: TextStyle(fontSize: 12, color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final bottom = MediaQuery.paddingOf(context).bottom;
      final height = box.maxHeight;
      final short = height < 500;
      final initial = math.max(
        .61,
        (short ? 300 : 355) + bottom > height
            ? 1.0
            : ((short ? 300 : 355) + bottom) / height,
      );
      final minimum = math.min(
        initial,
        ((short ? 216 : 276) + bottom) / height,
      );
      return DraggableScrollableSheet(
        controller: sheet,
        expand: false,
        initialChildSize: initial,
        minChildSize: minimum,
        snap: true,
        snapSizes: [if (initial > minimum && initial < 1) initial],
        builder: (context, scroll) => Material(
          color: _queueSurface,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: player,
              builder: (context, _) {
                final order = player.queueFromCurrent;
                final extent = short ? 58.0 : 71.0;
                return Column(
                  children: [
                    header(height, initial, minimum),
                    SizedBox(
                      height: extent,
                      child: row(order.first, 0, extent - 18),
                    ),
                    Expanded(
                      child: ShaderMask(
                        shaderCallback: (rect) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [0, .91, 1],
                        ).createShader(rect),
                        blendMode: BlendMode.dstIn,
                        child: ReorderableListView.builder(
                          scrollController: scroll,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 28),
                          buildDefaultDragHandles: false,
                          itemExtent: extent,
                          itemCount: order.length - 1,
                          onReorderItem: (from, to) =>
                              player.editQueue(from + 1, to + 1),
                          itemBuilder: (_, i) =>
                              row(order[i + 1], i + 1, extent - 18),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 5, 18, 10),
                      child: SizedBox(
                        height: short ? 54 : 66,
                        child: Row(
                          children: [
                            action(
                              'Mix',
                              Icons.tune_rounded,
                              player._fadeMs != 320 && player._fadeMs > 0,
                              () => options(true),
                            ),
                            action(
                              'Shuffle',
                              Icons.shuffle_rounded,
                              player.shuffle,
                              player.toggleShuffle,
                            ),
                            action(
                              'Repeat',
                              Icons.repeat_one_rounded,
                              player.repeat,
                              player.toggleRepeat,
                            ),
                            action(
                              'Timer',
                              Icons.timer_outlined,
                              player.sleepTimer != null,
                              () => options(false),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

// Android exposes connected outputs, which may differ from the selected route.
class _QueueOutput extends StatefulWidget {
  const _QueueOutput();
  @override
  State<_QueueOutput> createState() => _QueueOutputState();
}

class _QueueOutputState extends State<_QueueOutput> {
  late final devices = outputs();
  Stream<String> outputs() {
    if (kIsWeb ||
        ![
          TargetPlatform.android,
          TargetPlatform.iOS,
        ].contains(defaultTargetPlatform)) {
      return const Stream.empty();
    }
    // audio_session marks its connected-device type enum experimental.
    const headphones = {
      // ignore: experimental_member_use
      session.AudioDeviceType.bluetoothA2dp,
      // ignore: experimental_member_use
      session.AudioDeviceType.wiredHeadphones,
      // ignore: experimental_member_use
      session.AudioDeviceType.wiredHeadset,
      // ignore: experimental_member_use
      session.AudioDeviceType.usbAudio,
    };
    return session.AudioSession.instance
        .asStream()
        .asyncExpand((audio) => audio.devicesStream)
        .map(
          (devices) =>
              devices
                  .where((d) => d.isOutput && headphones.contains(d.type))
                  .firstOrNull
                  ?.name ??
              '',
        )
        .distinct();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<String>(
    stream: devices,
    builder: (_, s) {
      final hasDevice = s.data?.isNotEmpty == true;
      return Row(
        children: [
          Icon(
            hasDevice ? Icons.headphones_rounded : Icons.phone_android_rounded,
            size: 16,
            color: _queueAccent,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              hasDevice ? 'Connected · ${s.data}' : 'This device',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _queueAccent),
            ),
          ),
        ],
      );
    },
  );
}

Future<void> _queueOptions(
  BuildContext context,
  _Player player,
  bool mix,
) async {
  final choices = mix
      ? const {
          0: 'Off',
          320: 'Default · 0.32 seconds',
          1000: '1 second',
          3000: '3 seconds',
          5000: '5 seconds',
        }
      : const {
          5: '5 minutes',
          10: '10 minutes',
          15: '15 minutes',
          30: '30 minutes',
          45: '45 minutes',
          60: '1 hour',
          0: 'Turn off timer',
        };
  final selected = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: _queueSurface,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                mix ? 'Mix · Crossfade' : 'Sleep timer',
                style: const TextStyle(fontWeight: _bold, fontSize: 21),
              ),
              subtitle: mix
                  ? const Text('Overlap songs when the next track is ready.')
                  : player.sleepUntil == null
                  ? null
                  : Text(
                      'Pause at ${TimeOfDay.fromDateTime(player.sleepUntil!).format(ctx)}',
                    ),
            ),
            for (final entry in choices.entries)
              if (mix || entry.key != 0 || player.sleepUntil != null)
                ListTile(
                  title: Text(entry.value),
                  trailing: mix && player._fadeMs == entry.key
                      ? const Icon(Icons.check_rounded, color: _queueAccent)
                      : null,
                  onTap: () => Navigator.pop(ctx, entry.key),
                ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || selected == null) return;
  if (mix) {
    player.setFade(selected);
  } else {
    player.setSleepTimer(selected == 0 ? null : selected);
  }
}
