import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/storage/session_cache.dart';
import '../data/auth_api.dart';
import '../data/user.dart';

final authControllerProvider = AsyncNotifierProvider<AuthController, User?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<User?> {
  AuthController({this.openCache = SessionCache.new});
  final SessionCache? Function(String) openCache;
  SessionCache? _cache;
  SessionCache? get cache => _cache;

  Future<void> _saveProfile(User user) async {
    await _cache?.write('profile', {
      'id': user.id,
      'email': user.email,
      'display_name': user.displayName,
      'avatar_url': user.avatarUrl,
      'bio': user.bio,
    }, const Duration(hours: 1));
  }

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
      final cache = openCache(token);
      _cache = cache;
      final cached = await cache?.read<User>(
        'profile',
        (json) => User.fromJson(json),
      );
      if (cached != null) return cached;
      final user = await _api.me();
      await _saveProfile(user);
      return user;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await storage.clear();
        return null;
      }
      rethrow; // offline etc: don't wipe the token
    }
  }

  Future<void> _forceLogout() async {
    final cache = _cache;
    _cache = null;
    await ref.read(tokenStorageProvider).clear();
    await cache?.clear();
    state = const AsyncData(null);
  }

  Future<void> _complete(AuthResult r) async {
    await ref.read(tokenStorageProvider).write(r.token);
    _cache = openCache(r.token);
    await _saveProfile(r.user);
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

  Future<void> _applyProfile(Future<User> Function(User) request) async {
    final current = state.value!;
    final updated = await request(current);
    if (!ref.mounted || state.value != current || updated.id != current.id) {
      return;
    }
    state = AsyncData(updated);
    await _saveProfile(updated);
  }

  Future<void> editProfile(String name, String bio) =>
      _applyProfile((_) => _api.editProfile(name, bio));
  Future<void> avatar(Uint8List? bytes) => _applyProfile(
    (user) async => User(
      id: user.id,
      email: user.email,
      displayName: user.displayName,
      bio: user.bio,
      avatarUrl: await _api.avatar(bytes),
    ),
  );
  Future<void> logout() async {
    try {
      await _api.logout(); // best effort
    } catch (_) {}
    await GoogleSignIn.instance.signOut().catchError((_) {});
    await _forceLogout();
  }
}
