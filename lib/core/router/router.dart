import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/state/auth_controller.dart';
import '../../features/auth/ui/code_page.dart';
import '../../features/auth/ui/login_page.dart';
import '../../features/auth/ui/signup_page.dart';
import '../../features/onboarding/ui/get_started_page.dart';
import '../../features/music/studio_page.dart';
import '../../features/music/home_page.dart';
import '../../features/music/music_api.dart';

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
          loc == '/get-started' ||
          loc == '/login' ||
          loc == '/code' ||
          loc == '/signup';

      if (!loggedIn) return inAuth ? null : '/get-started';
      if (inAuth || loc == '/splash') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/get-started', builder: (_, _) => const GetStartedPage()),
      GoRoute(
        path: '/splash',
        builder: (_, _) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/signup', builder: (_, _) => const SignupPage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/code',
        builder: (_, s) => CodePage(email: s.extra as String),
      ),
      GoRoute(
        path: '/',
        builder: (context, _) => Consumer(
          builder: (context, watch, _) => HomePage(
            key: ObjectKey(watch.watch(musicProvider)),
            api: watch.watch(musicProvider),
            listener: watch.watch(authControllerProvider).value,
            onProfile: () => context.push('/studio'),
          ),
        ),
      ),
      GoRoute(path: '/studio', builder: (_, _) => const StudioPage()),
    ],
  );
});
