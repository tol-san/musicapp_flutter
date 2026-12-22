typedef LyricCue = ({int startMs, String text});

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
        cues.add((startMs: ms, text: line));
      } else {
        return SongLyrics(text);
      }
    }
    return SongLyrics(text, cues);
  }

  // Last line that has started, including when seeking backwards.
  int lineAt(int positionMs) {
    var lo = 0, hi = lines.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (lines[mid].startMs <= positionMs) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo - 1;
  }
}
