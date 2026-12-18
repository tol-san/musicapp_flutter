import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/network/dio_client.dart';
import '../data/auth_api.dart';
import '../data/user.dart';

final authControllerProvider = AsyncNotifierProvider<AuthController, User?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<User?> {
  AuthApi get _api => ref.read(authApiProvider);

  @override
  Future<User?> build() async {
    // any 401 from a protected endpoint => drop session
    Future.microtask(
      () =>
          ref.read(unauthorizedCallbackProvider.notifier).state = _forceLogout,
    );

    final storage = ref.read(tokenStorageProvider);
    final token = await storage.read();
    if (token == null) return null;

    try {
      return await _api.me();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await storage.clear();
        return null;
      }
      rethrow; // offline etc: don't wipe the token
    }
  }

  Future<void> _forceLogout() async {
    await ref.read(tokenStorageProvider).clear();
    state = const AsyncData(null);
  }

  Future<void> _complete(AuthResult r) async {
    await ref.read(tokenStorageProvider).write(r.token);
    state = AsyncData(r.user);
  }

  // Methods throw on failure so the UI can show the message.
  Future<void> login(String email, String password) async =>
      _complete(await _api.login(email, password));

  Future<void> resetPassword(
    String grant,
    String password,
    String confirmation,
  ) async => _complete(await _api.resetPassword(grant, password, confirmation));

  Future<void> sendCode(String email) => _api.emailStart(email);

  Future<void> verifyCode(String email, String code) async =>
      _complete(await _api.emailVerify(email, code));

  Future<void> createAccount({
    required String grant,
    required String password,
    required String name,
  }) async => _complete(
    await _api.finishSignup(grant: grant, password: password, name: name),
  );

  Future<void> signInWithGoogle() async {
    final acct = await GoogleSignIn.instance.authenticate();
    final idToken = acct.authentication.idToken;
    if (idToken == null) throw Exception('No Google ID token');
    await _complete(await _api.google(idToken));
  }

  Future<void> logout() async {
    try {
      await _api.logout(); // best effort
    } catch (_) {}
    await GoogleSignIn.instance.signOut().catchError((_) {});
    await _forceLogout();
  }
}
