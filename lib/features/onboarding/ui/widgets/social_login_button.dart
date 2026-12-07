import 'package:material_ui/material_ui.dart';

enum SocialProvider {
  google,
  facebook,
  apple,
}

class SocialLoginButton extends StatelessWidget {
  final SocialProvider provider;
  final String label;
  final VoidCallback onPressed;

  const SocialLoginButton({
    super.key,
    required this.provider,
    required this.label,
    required this.onPressed,
  });

  Widget _buildIcon() {
    switch (provider) {
      case SocialProvider.google:
        return const Text(
          'G',
          style: TextStyle(
            color: Color(0xFF4285F4),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        );

      case SocialProvider.facebook:
        return Container(
          width: 23,
          height: 23,
          decoration: const BoxDecoration(
            color: Color(0xFF1877F2),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Text(
            'f',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        );

      case SocialProvider.apple:
        return const Icon(
          Icons.phone_iphone,
          color: Colors.white,
          size: 22,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(
            color: Colors.white,
            width: 1.2,
          ),
          backgroundColor: const Color(0x22000000),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 35,
              child: Center(child: _buildIcon()),
            ),

            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(width: 35),
          ],
        ),
      ),
    );
  }
}