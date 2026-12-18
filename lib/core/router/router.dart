import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/state/auth_controller.dart';
import '../../features/auth/ui/code_page.dart';
import '../../features/auth/ui/login_page.dart';
import '../../features/onboarding/ui/onboarding_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);

  return GoRouter(
    refreshListenable: refresh,
    initialLocation: '/',
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoading) return '/splash';

      final loggedIn = auth.value != null;
      final loc = state.matchedLocation;
      final inAuth =
          loc == '/onboarding' ||
          loc == '/get-started' ||
          loc == '/login' ||
          loc == '/code';

      if (!loggedIn) return inAuth ? null : '/onboarding';
      if (inAuth || loc == '/splash') return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/get-started',
        builder: (_, _) => const OnboardingPage(initialPage: 2),
      ),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingPage()),
      GoRoute(
        path: '/splash',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/code',
        builder: (_, s) => CodePage(email: s.extra as String),
      ),
      GoRoute(path: '/', builder: (_, _) => const HomePlaceholder()),
    ],
  );
});

class HomePlaceholder extends ConsumerWidget {
  const HomePlaceholder({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: Center(child: Text('Hello ${user?.displayName ?? user?.email}')),
    );
  }
}
