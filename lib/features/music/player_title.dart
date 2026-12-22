import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

class PlayerTitle extends StatelessWidget {
  const PlayerTitle(this.title, {super.key, required this.compact});

  final String title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.copyWith(
      fontSize: compact ? 18 : 20,
      height: 1.3,
      fontWeight: FontWeight.w600,
    );
    return ScrollingTitle(title, style: style);
  }
}

class ScrollingTitle extends StatelessWidget {
  const ScrollingTitle(this.title, {super.key, required this.style});

  final String title;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final label = Text(title, style: style, maxLines: 1, softWrap: false);
    return LayoutBuilder(
      builder: (context, box) {
        final width = TextPainter.computeWidth(
          text: TextSpan(text: title, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        );
        if (width <= box.maxWidth) return label;
        if (MediaQuery.disableAnimationsOf(context)) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: label,
          );
        }
        const gap = 32.0;
        final duration = Duration(milliseconds: ((width + gap) * 32).round());
        return ClipRect(
          child: OverflowBox(
            fit: OverflowBoxFit.deferToChild,
            alignment: AlignmentDirectional.centerStart,
            maxWidth: double.infinity,
            child: _TitleLoop(
              key: ValueKey((title, duration)),
              duration: duration,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  label,
                  const SizedBox(width: gap),
                  ExcludeSemantics(
                    child: RichText(
                      text: TextSpan(text: title, style: style),
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                  const SizedBox(width: gap),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TitleLoop extends StatefulWidget {
  const _TitleLoop({super.key, required this.duration, required this.child});
  final Duration duration;
  final Widget child;

  @override
  State<_TitleLoop> createState() => _TitleLoopState();
}

class _TitleLoopState extends State<_TitleLoop>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SlideTransition(
    textDirection: Directionality.of(context),
    // One half of the row is exactly one title and its trailing gap.
    position: Tween(
      begin: Offset.zero,
      end: const Offset(-.5, 0),
    ).animate(_controller),
    child: widget.child,
  );
}
