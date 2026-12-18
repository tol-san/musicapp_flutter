import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import '../state/auth_controller.dart';

class GoogleButton extends ConsumerStatefulWidget {
  const GoogleButton({
    super.key,
    required this.onBusy,
    this.enabled = true,
    this.style,
  });

  final ValueChanged<bool> onBusy;
  final bool enabled;
  final ButtonStyle? style;

  @override
  ConsumerState<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends ConsumerState<GoogleButton> {
  bool _pending = false;

  Future<void> _signIn() async {
    if (_pending || !widget.enabled) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _pending = true;
    widget.onBusy(true);
    try {
      await ref.read(authControllerProvider.notifier).signInWithGoogle();
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        GoogleSignInException(code: GoogleSignInExceptionCode.canceled) => null,
        GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError,
        ) =>
          'Google sign-in isn’t set up for this app. Use email for now.',
        DioException(response: null) =>
          'Couldn’t reach the server. Check your connection and try again.',
        DioException(response: Response(statusCode: 403)) =>
          'Choose a Google account with a verified email address.',
        _ => 'Google sign-in failed. Try again or use email.',
      };
      if (message == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        _pending = false;
        widget.onBusy(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: widget.style,
    onPressed: widget.enabled ? _signIn : null,
    icon: const _GoogleMark(),
    label: const Text('Continue with Google'),
  );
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
