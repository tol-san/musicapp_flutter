part of 'studio_page.dart';

class _Reports extends StatefulWidget {
  const _Reports({
    required this.api,
    required this.days,
    required this.audience,
    required this.onDays,
  });
  final MusicApi api;
  final int days;
  final bool audience;
  final ValueChanged<int> onDays;
  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  Metric metric = Metric.plays;
  bool all = false;
  int? selected;
  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  segments: [
                    for (final d in [7, 30, 90])
                      ButtonSegment(value: d, label: Text('$d days')),
                  ],
                  selected: {days},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) {
                    selected = null;
                    widget.onDays(v.first);
                  },
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: widget.audience
              ? _Feed<Audience>(
                  'Audience',
                  () => widget.api.audience(days),
                  audience,
                  key: ValueKey('audience$days'),
                )
              : _Feed<Dashboard>(
                  'Overview',
                  () => widget.api.dashboard(days),
                  dashboard,
                  key: ValueKey('overview$days'),
                ),
        ),
      ],
    );
  }

  List<Widget> dashboard(
    BuildContext context,
    Dashboard stats,
    VoidCallback refresh,
  ) {
    final songs = all ? stats.songs : stats.top;
    Widget value(String label, int count, IconData icon) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _pale,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _accent, size: 22),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(_count(count), style: _heading),
            ),
            Text(label, style: _hint),
          ],
        ),
      ),
    );
    return [
      Row(
        children: [
          value('Plays', stats.plays, Icons.play_circle_outline),
          const SizedBox(width: 10),
          value('Listeners', stats.listeners, Icons.headphones_rounded),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          value('Followers now', stats.followers, Icons.people_outline),
          const SizedBox(width: 10),
          value('Likes now', stats.likes, Icons.favorite_outline),
        ],
      ),
      _gap,
      Row(
        children: [
          Expanded(
            child: Text(all ? 'All songs' : 'Top songs', style: _subhead),
          ),
          if (stats.songs.isNotEmpty)
            TextButton(
              onPressed: () => setState(() => all = !all),
              child: Text(all ? 'Top five' : 'View all'),
            ),
        ],
      ),
      if (songs.isEmpty)
        Text(
          stats.songs.isEmpty
              ? 'Upload your first song in Music.'
              : 'No plays in this period.',
          style: _hint,
        ),
      for (final (i, s) in songs.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: _pale,
            child: Text('${i + 1}', style: const TextStyle(color: _accent)),
          ),
          title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${_count(s.listeners)} listeners · ${_count(s.likes)} likes now',
            style: _hint,
          ),
          trailing: Text('${_count(s.plays)} ▶'),
          onTap: () => _open(context, _track(widget.api, s.id), refresh),
        ),
    ];
  }

  List<Widget> audience(
    BuildContext context,
    Audience report,
    VoidCallback refresh,
  ) {
    final field = metric.field;
    final int? diff = report.change[field];
    final current = report.current[field] as int;
    final previous = report.previous[field] as int;
    final daily = report.daily;
    final index = selected ?? daily.length - 1;
    final values = [for (final d in daily) d[field] as int];
    final peak = values.fold(1, (v, n) => math.max(v, n.abs()));
    final start = DateTime.parse(daily[index]['starts_at']);
    final maxListeners = report.countries.isEmpty
        ? 1
        : report.countries.first['unique_listeners'] as int;
    return [
      Text('${_stamp(report.start)} – ${_stamp(report.end)}', style: _hint),
      Wrap(
        spacing: 6,
        children: [
          for (final m in Metric.values)
            ChoiceChip(
              label: Text(m.label),
              selected: metric == m,
              showCheckmark: false,
              onSelected: (_) => setState(() {
                metric = m;
                selected = null;
              }),
            ),
        ],
      ),
      _gap,
      DecoratedBox(
        decoration: BoxDecoration(
          color: _pale,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_count(current)} ${metric.label.toLowerCase()}',
                style: _heading,
              ),
              if (diff != null)
                Text(
                  '${diff > 0 ? '+' : ''}${_count(diff)} vs. previous ${widget.days} days (${_count(previous)})',
                  style: _hint,
                )
              else
                Text(
                  'Changes recorded since ${_stamp(report.since)}. A full comparison is not available yet.',
                  style: _hint,
                ),
              _gap,
              LayoutBuilder(
                builder: (context, box) {
                  void select(double x) => setState(
                    () => selected = (x / box.maxWidth * daily.length)
                        .floor()
                        .clamp(0, daily.length - 1),
                  );
                  String point(int i) =>
                      "${_stamp(DateTime.parse(daily[i]['starts_at']))}: ${values[i]}";
                  return Semantics(
                    label: 'Daily ${metric.label}',
                    value: point(index),
                    decreasedValue: index == 0 ? null : point(index - 1),
                    increasedValue: index == values.length - 1
                        ? null
                        : point(index + 1),
                    onIncrease: index == values.length - 1
                        ? null
                        : () => setState(() => selected = index + 1),
                    onDecrease: index == 0
                        ? null
                        : () => setState(() => selected = index - 1),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (e) => select(e.localPosition.dx),
                      onHorizontalDragUpdate: (e) => select(e.localPosition.dx),
                      child: SizedBox(
                        height: 140,
                        child: CustomPaint(
                          size: Size(box.maxWidth, 140),
                          painter: _Bars(values, peak, index),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_date(report.start), style: _hint),
                  Text(_date(report.end), style: _hint),
                ],
              ),
              const Divider(),
              Text('${_stamp(start)} · 24 hours', style: _hint),
              Text(
                '${_count(values[index])} ${metric.label.toLowerCase()}',
                style: _subhead,
              ),
              if (metric.engagement &&
                  daily[index]['engagement_complete'] != true)
                const Text('Incomplete history for this day', style: _hint),
            ],
          ),
        ),
      ),
      _gap,
      const Text('Listeners by country', style: _subhead),
      const SizedBox(height: 6),
      const Text(
        'Countries appear after 5 distinct listeners share their country. All plays count toward the total.',
        style: _hint,
      ),
      if (report.countries.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 14),
          child: Text('No countries to show yet.'),
        ),
      for (final c in report.countries)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text(c['country_code'], style: _subhead)),
                  Text(
                    "${_count(c['unique_listeners'])} listeners · ${_count(c['plays'])} plays",
                    style: _hint,
                  ),
                ],
              ),
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: c['unique_listeners'] / maxListeners,
                color: _accent,
                backgroundColor: _pale,
                minHeight: 6,
              ),
            ],
          ),
        ),
    ];
  }
}

class _Bars extends CustomPainter {
  const _Bars(this.values, this.peak, this.selected);
  final List<int> values;
  final int peak, selected;
  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / values.length;
    final signed = values.any((v) => v < 0);
    final base = signed ? size.height / 2 : size.height - 1;
    final paint = Paint()..color = _line;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), paint);
    for (final (i, v) in values.indexed) {
      final x = step * (i + .5);
      final y = base - v / peak * (base - 3);
      paint.color = i == selected
          ? _ink
          : v < 0
          ? const Color(0xffc44e60)
          : _accent;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, (base + y) / 2),
            width: step * .74,
            height: math.max(i == selected ? 4 : 1, (base - y).abs()),
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.values != values || old.selected != selected;
}
