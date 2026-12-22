part of 'studio_page.dart';

const _canvas = Colors.white;
const _ink = Colors.black;
const _line = Color(0xffd9d9d9);
const _hint = TextStyle(color: Color(0xff606060), fontSize: 13, height: 1.5);
final _actionStyle = FilledButton.styleFrom(
  backgroundColor: _ink,
  foregroundColor: Colors.white,
  minimumSize: const Size(0, 52),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
);

class _AudioPicker extends StatelessWidget {
  const _AudioPicker({required this.onPick});
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      color: _ink,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          SizedBox(
            height: 72,
            width: double.infinity,
            child: CustomPaint(
              painter: const _Waveform(),
              child: const Center(
                child: Icon(
                  Icons.cloud_upload_outlined,
                  size: 54,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: _ink,
              minimumSize: const Size(180, 48),
            ),
            onPressed: onPick,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Choose audio',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Waveform extends CustomPainter {
  const _Waveform();
  @override
  void paint(Canvas canvas, Size size) {
    const levels = [
      8,
      16,
      11,
      23,
      36,
      18,
      30,
      52,
      33,
      17,
      29,
      43,
      22,
      13,
      26,
      12,
    ];
    final brush = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final center = size.center(Offset.zero);
    for (var i = 0; i < levels.length; i++) {
      final distance = 40 + (center.dx - 44) * i / (levels.length - 1);
      brush.color = Colors.white.withValues(
        alpha: .58 - .45 * i / levels.length,
      );
      for (final side in [-1, 1]) {
        final x = center.dx + side * distance;
        final h = levels[i] / 2;
        canvas.drawLine(
          Offset(x, center.dy - h),
          Offset(x, center.dy + h),
          brush,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Waveform oldDelegate) => false;
}

class _AudioFile extends StatelessWidget {
  const _AudioFile({required this.name, required this.size, this.onRemove});
  final String name;
  final int size;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfff3f3f3),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: _ink,
                  ),
                ),
                Text(
                  '${(size / 1048576).toStringAsFixed(2)} MiB',
                  style: _hint,
                ),
              ],
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: 'Remove audio',
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded),
            ),
        ],
      ),
    ),
  );
}

class _UploadProgress extends StatelessWidget {
  const _UploadProgress({required this.stage, this.progress, this.cancel});
  final String stage;
  final double? progress;
  final VoidCallback? cancel;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                stage,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (progress != null)
              Text(
                '${(progress! * 100).floor()}%',
                style: const TextStyle(color: _ink),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: progress,
          color: _ink,
          backgroundColor: _line,
          minHeight: 7,
          borderRadius: BorderRadius.circular(6),
        ),
        if (cancel != null)
          TextButton(onPressed: cancel, child: const Text('Cancel upload')),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.message, {this.isError = false});
  final bool isError;
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(
          color: isError ? Theme.of(context).colorScheme.error : _ink,
        ),
      ),
    ),
  );
}
