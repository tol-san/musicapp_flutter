import 'package:material_ui/material_ui.dart';

import 'social_login_button.dart';

class WelcomePage extends StatelessWidget {
  final VoidCallback onSignUp;
  final VoidCallback onLogin;
  final VoidCallback onGoogle;
  final VoidCallback onFacebook;
  final VoidCallback onApple;

  const WelcomePage({
    super.key,
    required this.onSignUp,
    required this.onLogin,
    required this.onGoogle,
    required this.onFacebook,
    required this.onApple,
  });

  final List<String> _collageImages = const [
    'assets/images/onboarding/collage_1.jpg',
    'assets/images/onboarding/collage_2.jpg',
    'assets/images/onboarding/collage_3.jpg',
    'assets/images/onboarding/collage_4.jpg',
    'assets/images/onboarding/collage_5.jpg',
    'assets/images/onboarding/collage_6.jpg',
    'assets/images/onboarding/collage_7.jpg',
    'assets/images/onboarding/collage_8.jpg',
    'assets/images/onboarding/collage_9.jpg',
    'assets/images/onboarding/collage_1.jpg',
    'assets/images/onboarding/collage_2.jpg',
    'assets/images/onboarding/collage_3.jpg',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080D53),
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          // Photo collage background
          Positioned(
            top: -100,
            left: -120,
            width: MediaQuery.of(context).size.width * 1.7,
            height: MediaQuery.of(context).size.height * 0.88,
            child: Transform.rotate(
              angle: -0.65,
              child: GridView.builder(
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.95,
                ),
                itemCount: _collageImages.length,
                itemBuilder: (context, index) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.asset(
                      _collageImages[index],
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.blueGrey.shade700,
                          child: const Icon(
                            Icons.music_note,
                            color: Colors.white,
                            size: 40,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),

          // Dark gradient overlay
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.38, 0.65, 1.0],
                  colors: [
                    Colors.transparent,
                    const Color(0x443C82D9),
                    const Color(0xEE09256C),
                    const Color(0xFF080D53),
                  ],
                ),
              ),
            ),
          ),

          // Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 27),
              child: Column(
                children: [
                  const Spacer(flex: 6),

                  const Text(
                    'Millions of Songs.\nFree on Noise 7',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      height: 1.45,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Sign up
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: onSignUp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF15283A),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: const Text(
                        'Sign up free',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  SocialLoginButton(
                    provider: SocialProvider.google,
                    label: 'Continue with Google',
                    onPressed: onGoogle,
                  ),

                  const SizedBox(height: 12),

                  SocialLoginButton(
                    provider: SocialProvider.facebook,
                    label: 'Continue with Facebook',
                    onPressed: onFacebook,
                  ),

                  const SizedBox(height: 12),

                  SocialLoginButton(
                    provider: SocialProvider.apple,
                    label: 'Continue with Apple',
                    onPressed: onApple,
                  ),

                  const Spacer(flex: 2),

                  // Login
                  TextButton(
                    onPressed: onLogin,
                    child: const Text(
                      'Log in',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}