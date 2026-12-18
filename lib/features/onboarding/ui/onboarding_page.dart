import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'get_started_page.dart';

import 'package:material_ui/material_ui.dart';

const _slides = [
  (
    image: 'welcome',
    title: 'Welcome & Personalised\nMusic Experience',
    description: '"Discover music like never before.\nTailored just for you."',
    colors: [Color(0xffbe73cf), Color(0xff7a2ba6)],
  ),
  (
    image: 'explore',
    title: 'Sync and Explore',
    description: 'Share your unique music playlist with your friends and family and jam on it\ntogether.',
    colors: [Color(0xff9e80d1), Color(0xff3744ab)],
  ),
];

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, this.initialPage = 0});
  final int initialPage;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  late final _controller = PageController(initialPage: widget.initialPage);
  late int _index = widget.initialPage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _show(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) _show(_index - 1);
      },
      child: PageView.builder(
        controller: _controller,
        onPageChanged: (page) => setState(() => _index = page),
        itemCount: _slides.length + 1,
        itemBuilder: (context, index) => index == _slides.length
            ? const GetStartedPage()
            : _intro(context, index),
      ),
    );
  }

  Widget _intro(BuildContext context, int index) {
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _slides[index].colors,
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final height = constraints.maxHeight;
              final width = math.min(480.0, constraints.maxWidth);
              final top = math.max(height * .075, padding.top + 10);
              return Column(
                children: [
                  SizedBox(height: top - 20),
                  Semantics(
                    label: 'Step ${index + 1} of 3',
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 16,
                            ),
                            height: 8,
                            width: i == index ? 23 : 8,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: math.max(4, height * .046 - 20)),
                  Expanded(
                    child: _Slide(index: index, width: width, height: height),
                  ),
                  SizedBox(
                    width: width - 36,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xfff6fcff),
                        foregroundColor: const Color(0xff0d2232),
                        minimumSize: const Size(0, 49),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      onPressed: () => _show(index + 1),
                      child: const Text('Next'),
                    ),
                  ),
                  SizedBox(
                    height: math.max(padding.bottom + 8, height * .0776),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.index,
    required this.width,
    required this.height,
  });
  final int index;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final slide = _slides[index];
    final path = 'assets/images/onboarding/${slide.image}';
    final photoHeight = math.min(height * .436, width * .944);
    final scale = math.min(1.0, width / 375);
    return SingleChildScrollView(
      child: Column(
        children: [
          SizedBox(
            width: width,
            height: photoHeight,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // The two blurred edge previews share a single image strip.
                for (final side in [
                  Alignment.centerLeft,
                  Alignment.centerRight,
                ])
                  Align(
                    alignment: side,
                    child: ClipRect(
                      child: Align(
                        alignment: side,
                        widthFactor: .5,
                        heightFactor: 1,
                        child: Image.asset(
                          '${path}_edges.webp',
                          width: width * 80 / 375,
                          height: photoHeight * 278 / 354,
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    '$path.webp',
                    width: photoHeight * 282 / 354,
                    height: photoHeight,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: height < 650 ? 12 : height * .064),
          SizedBox(
            width: width - 32,
            child: Text(
              slide.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 23 * scale,
                height: 32 / 23,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: width - 48,
            child: Text(
              slide.description,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15 * scale,
                height: 23 / 15,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
