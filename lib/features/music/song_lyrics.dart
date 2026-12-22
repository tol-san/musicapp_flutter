typedef LyricCue = ({int startMs, int? endMs, String text});

class SongLyrics {
  const SongLyrics(this.text, [this.lines = const []]);
  final String text;
  final List<LyricCue> lines;

  factory SongLyrics.fromJson(Map<String, dynamic> json) {
    final text = (json['lyrics'] as String).trim();
    final cues = <LyricCue>[];
    for (final item in json['lines'] as List? ?? const []) {
      if (item case {'start_ms': final int ms, 'text': final String line}) {
        if (ms < 0 || (cues.isNotEmpty && ms <= cues.last.startMs)) {
          return SongLyrics(text);
        }
        final end = item['end_ms'];
        cues.add((
          startMs: ms,
          endMs: end is int && end > ms ? end : null,
          text: line,
        ));
      } else {
        return SongLyrics(text);
      }
    }
    return SongLyrics(text, cues);
  }

  int displayLineAt(double seconds) =>
      lineAt((seconds * 1000).round(), leadMs: 250);
  int lineAt(int positionMs, {int leadMs = 0}) {
    // Start the visual transition early, but keep explicit end times intact.
    final startCutoff = positionMs + leadMs;
    var lo = 0, hi = lines.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (lines[mid].startMs <= startCutoff) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo == 0) return -1;
    final end = lines[lo - 1].endMs;
    return end != null && positionMs >= end ? -1 : lo - 1;
  }
}
