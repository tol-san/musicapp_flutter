import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/state/auth_controller.dart';
import 'album_wall.dart';

class GetStartedPage extends ConsumerStatefulWidget {
  const GetStartedPage({super.key});
  @override
  ConsumerState<GetStartedPage> createState() => _GetStartedPageState();
}

class _GetStartedPageState extends ConsumerState<GetStartedPage> {
  bool _busy = false;

  void _message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    _busy = true;
    try {
      await ref.read(authControllerProvider.notifier).signInWithGoogle();
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        _message('Google sign-in failed. Try again.');
      }
    } catch (_) {
      _message('Google sign-in failed. Try again.');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: const Color(0xff070b4b),
        body: LayoutBuilder(
          builder: (context, bounds) {
            final h = bounds.maxHeight;
            final width = math.min(440.0, bounds.maxWidth - 38);
            final compact = h < 700;
            final buttonStyle = OutlinedButton.styleFrom(
              minimumSize: const Size(0, 49),
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              textStyle: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xffa1b5fa), Color(0xff50b1fa)],
                    ),
                  ),
                ),
                const FractionallySizedBox(
                  alignment: Alignment.topCenter,
                  heightFactor: .70,
                  child: AlbumWall(),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x005cb1fa),
                        Color(0xc83b90dc),
                        Color(0xff070b4b),
                      ],
                      stops: [.39, .54, .69],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Millions of Songs.\nFree on Noise 7',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                              fontSize: 23,
                              height: 32 / 23,
                            ),
                          ),
                          SizedBox(height: compact ? 22 : h * .053),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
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
                            onPressed: () => context.push('/signup'),
                            child: const Text('Sign up free'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            style: buttonStyle,
                            onPressed: _google,
                            icon: const _GoogleMark(),
                            label: const Text('Continue with Google'),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            style: buttonStyle,
                            onPressed: () => _message(
                              'Apple sign-in is not available yet. Use email or Google.',
                            ),
                            icon: const Icon(Icons.apple, size: 22),
                            label: const Text('Continue with Apple'),
                          ),
                          SizedBox(height: compact ? 10 : 24),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              textStyle: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            onPressed: () => context.push('/login'),
                            child: const Text('Log in'),
                          ),
                          SizedBox(
                            height: math.max(bottom + 4, compact ? 16 : 48),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();
  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (rect) => const SweepGradient(
      colors: [
        Color(0xff4285f4),
        Color(0xff4285f4),
        Color(0xff34a853),
        Color(0xff34a853),
        Color(0xfffbbc05),
        Color(0xfffbbc05),
        Color(0xffea4335),
        Color(0xffea4335),
        Color(0xff4285f4),
      ],
      stops: [0, .13, .13, .43, .43, .57, .57, .88, .88],
    ).createShader(rect),
    child: const Icon(Icons.g_mobiledata, size: 28),
  );
}
