import 'package:material_ui/material_ui.dart';

import 'widgets/onboarding_slide.dart';
import 'widgets/welcome_page.dart';

class OnboardingPage extends StatefulWidget {
  final VoidCallback? onSignUp;
  final VoidCallback? onLogin;
  final VoidCallback? onGoogle;
  final VoidCallback? onFacebook;
  final VoidCallback? onApple;

  const OnboardingPage({
    super.key,
    this.onSignUp,
    this.onLogin,
    this.onGoogle,
    this.onFacebook,
    this.onApple,
  });

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();

  void _nextPage() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  void _handleAction(String action, VoidCallback? callback) {
    if (callback != null) {
      callback();
      return;
    }

    // Temporary UI-only feedback.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$action UI is ready.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        children: [
          OnboardingSlide(
            imagePath: 'assets/images/onboarding/personalised.jpg',
            title: 'Welcome & Personalised\nMusic Experience',
            description:
                '"Discover music like never before.\n'
                'Tailored just for you."',
            onNext: _nextPage,
            gradientColors: const [
              Color(0xFFC16ACB),
              Color(0xFF9638AE),
            ],
          ),

          OnboardingSlide(
            imagePath: 'assets/images/onboarding/sync.jpg',
            title: 'Sync and Explore',
            description:
                'Share your unique music playlist with your '
                'friends and family and jam on it together.',
            onNext: _nextPage,
            gradientColors: const [
              Color(0xFF927BD2),
              Color(0xFF344CB5),
            ],
          ),

          WelcomePage(
            onSignUp: () => _handleAction('Sign up', widget.onSignUp),
            onLogin: () => _handleAction('Login', widget.onLogin),
            onGoogle: () => _handleAction('Google login', widget.onGoogle),
            onFacebook: () =>
                _handleAction('Facebook login', widget.onFacebook),
            onApple: () => _handleAction('Apple login', widget.onApple),
          ),
        ],
      ),
    );
  }
}