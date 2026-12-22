import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'core/config/env.dart';
import 'core/router/router.dart';
import 'features/music/home_page.dart' show initializeMusicService;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Future<void> initialize(String name, Future<void> Function() start) async {
    try {
      await start().timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('$name initialization failed (${error.runtimeType})');
    }
  }

  await Future.wait([
    initialize(
      'System UI',
      () => SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
    ),
    initialize('Audio', initializeMusicService),
    initialize(
      'Google',
      () => GoogleSignIn.instance.initialize(
        serverClientId: Env.googleServerClientId,
      ),
    ),
  ]);
  runApp(const ProviderScope(child: App()));
}

// app.dart
class App extends ConsumerWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Noise 7',
    debugShowCheckedModeBanner: false,
    routerConfig: ref.watch(routerProvider),
    theme: ThemeData(
      useMaterial3: true,
      fontFamilyFallback: const ['GoogleSansKhmer'],
    ),
  );
}
