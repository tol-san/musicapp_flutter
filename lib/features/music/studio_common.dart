part of 'studio_page.dart';

const _heading = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w600,
  height: 1.25,
);
const _subhead = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
const _accent = Color(0xff3058ce);
const _pale = Color(0xfff3f5fa);
const _gap = SizedBox(height: 16);
String _date(DateTime t) => t.toLocal().toIso8601String().substring(0, 10);
String _stamp(DateTime t) =>
    '${_date(t)}  ${t.toLocal().toIso8601String().substring(11, 16)}';
String _message(Object e) => e is FormatException ? e.message : apiError(e);
String _count(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
  (m) => '${m[1]},',
);

class _Feed<T> extends StatefulWidget {
  const _Feed(
    this.title,
    this.load,
    this.content, {
    super.key,
    this.poll,
    this.showRefresh = true,
  });
  final bool showRefresh;
  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(BuildContext, T, VoidCallback) content;
  final Duration? Function(T)? poll;
  @override
  State<_Feed<T>> createState() => _FeedState<T>();
}

class _FeedState<T> extends State<_Feed<T>> {
  T? data;
  String? error;
  bool loading = false;
  Timer? timer;
  int version = 0;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    if (!mounted) return;
    timer?.cancel();
    final v = ++version;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.load();
      if (!mounted || v != version) return;
      data = result;
      final delay = widget.poll?.call(result);
      if (delay != null) timer = Timer(delay, refresh);
    } catch (e) {
      if (mounted && v == version) error = _message(e);
    } finally {
      if (mounted && v == version) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      Row(
        children: [
          Expanded(child: Text(widget.title, style: _heading)),
          if (widget.showRefresh)
            IconButton(
              tooltip: 'Refresh',
              onPressed: loading ? null : refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      SizedBox(
        height: 2,
        child: loading ? const LinearProgressIndicator() : null,
      ),
      if (error != null) ...[
        _Notice(error!, isError: true),
        TextButton(onPressed: refresh, child: const Text('Retry')),
      ],
      const SizedBox(height: 10),
      if (data != null) ...widget.content(context, data as T, refresh),
    ];
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        itemCount: rows.length,
        itemBuilder: (_, i) => rows[i],
      ),
    );
  }
}

class _Art extends StatelessWidget {
  const _Art(this.url, {this.size = 48, this.bytes, this.placeholder});
  final Widget? placeholder;
  final Uint8List? bytes;
  final String? url;
  final double size;
  @override
  Widget build(BuildContext context) {
    final fallback =
        placeholder ??
        ColoredBox(
          color: _pale,
          child: Center(
            child: Image.asset(
              'assets/images/home/track_note.png',
              width: size * .52,
              excludeFromSemantics: true,
            ),
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: size,
        child: bytes == null && (url == null || url!.trim().isEmpty)
            ? fallback
            : Image(
                image: ResizeImage.resizeIfNeeded(
                  (size * 3).round(),
                  null,
                  bytes == null ? NetworkImage(url!) : MemoryImage(bytes!),
                ),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => Tooltip(
                  message: 'Could not load cover. Refresh to retry.',
                  child: fallback,
                ),
              ),
      ),
    );
  }
}

Future<void> _open(
  BuildContext context,
  Widget child,
  VoidCallback refresh,
) async {
  final theme = Theme.of(context);
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => Theme(
        data: theme,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (context.mounted) refresh();
}

Future<bool> _confirm(
  BuildContext context,
  String title,
  String text,
  String label,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(label),
          ),
        ],
      ),
    ) ??
    false;

class _Action extends StatefulWidget {
  const _Action.compact(this.label, this.run)
    : icon = null,
      primary = true,
      danger = false,
      enabled = true;

  const _Action(
    this.label,
    this.icon,
    this.run, {
    this.primary = false,
    this.danger = false,
    this.enabled = true,
  });
  final String label;
  final IconData? icon;
  final Future<void> Function() run;
  final bool primary, danger, enabled;
  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  bool busy = false;
  Future<void> submit() async {
    if (busy || !widget.enabled) return;
    setState(() => busy = true);
    try {
      await widget.run();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text(_message(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = busy || !widget.enabled;
    final icon = Icon(widget.icon, size: 20);
    final label = Text(widget.label);
    if (widget.icon == null) {
      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: _ink,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          minimumSize: const Size(80, 36),
        ),
        onPressed: disabled ? null : submit,
        child: label,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: widget.primary
          ? FilledButton.icon(
              style: _actionStyle,
              onPressed: disabled ? null : submit,
              icon: icon,
              label: label,
            )
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: widget.danger ? const Color(0xffac2639) : _ink,
                side: const BorderSide(color: _line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: disabled ? null : submit,
              icon: icon,
              label: label,
            ),
    );
  }
}

Future<void> _pickArt(MusicApi api, {int? album, int? track}) async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg'],
  );
  if (file == null) return;
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (bytes.length + chunk.length > 5 * 1024 * 1024) {
      throw const FormatException('Choose a JPEG or PNG up to 5 MiB.');
    }
    bytes.add(chunk);
  }
  await api.artwork(bytes.takeBytes(), album: album, track: track);
}
