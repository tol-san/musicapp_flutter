import 'package:material_ui/material_ui.dart';

class AlbumWall extends StatefulWidget {
  const AlbumWall({super.key});

  @override
  State<AlbumWall> createState() => _AlbumWallState();
}

class _AlbumWallState extends State<AlbumWall>
    with SingleTickerProviderStateMixin {
  late final _scroll = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 28),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.stop();
    } else if (!_scroll.isAnimating) {
      _scroll.repeat();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRect(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final scale = bounds.maxWidth / 750;
          final period = 922 * scale;
          final tile = RepaintBoundary(
            child: ClipPath(
              clipper: const _AlbumStrip(),
              child: Image.asset(
                'assets/images/onboarding/albums.png',
                fit: BoxFit.fill,
              ),
            ),
          );
          return AnimatedBuilder(
            animation: _scroll,
            builder: (context, strip) => Transform.translate(
              offset: Offset(0, -_scroll.value * period),
              child: strip,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (
                  int i = 0;
                  i <= (bounds.maxHeight / period).ceil() + 1;
                  i++
                )
                  Positioned(
                    top: i * period - 470 * scale,
                    left: 0,
                    width: bounds.maxWidth,
                    height: 1624 * scale,
                    child: tile,
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

// Follow the transparent gutters in the supplied 750 × 1624 collage.
// Two rows span 922 source pixels. The last row sits slightly lower on the right.
class _AlbumStrip extends CustomClipper<Path> {
  const _AlbumStrip();
  @override
  Path getClip(Size size) {
    final s = size.width / 750;
    return Path()
      ..moveTo(0, 328 * s)
      ..lineTo(91 * s, 427 * s)
      ..lineTo(321 * s, 217 * s)
      ..lineTo(551 * s, 467 * s)
      ..lineTo(750 * s, 285 * s)
      ..lineTo(750 * s, 1230 * s)
      ..lineTo(551 * s, 1410 * s)
      ..lineTo(321 * s, 1145 * s)
      ..lineTo(91 * s, 1349 * s)
      ..lineTo(0, 1250 * s)
      ..close();
  }

  @override
  bool shouldReclip(_AlbumStrip oldClipper) => false;
}
