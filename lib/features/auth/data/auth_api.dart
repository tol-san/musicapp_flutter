import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import 'user.dart';

typedef AuthResult = ({String token, User user});

final authApiProvider = Provider((ref) => AuthApi(ref.watch(dioProvider)));

class AuthApi {
  AuthApi(this._dio);
  final Dio _dio;

  AuthResult _parse(Response r) => (
    token: r.data['token'] as String,
    user: User.fromJson(r.data['user'] as Map<String, dynamic>),
  );

  Future<AuthResult> login(String email, String password) async => _parse(
    await _dio.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    ),
  );

  Future<void> requestPasswordReset(String email) =>
      _dio.post('/auth/password/start', data: {'email': email});

  Future<String> verifyPasswordReset(String email, String code) async {
    final response = await _dio.post(
      '/auth/password/verify',
      data: {'email': email, 'code': code},
    );
    return response.data['grant'] as String;
  }

  Future<AuthResult> resetPassword(
    String grant,
    String password,
    String confirmation,
  ) async => _parse(
    await _dio.post(
      '/auth/password/reset',
      data: {
        'grant': grant,
        'password': password,
        'confirm_password': confirmation,
      },
    ),
  );

  Future<void> emailStart(String email) =>
      _dio.post('/auth/email/start', data: {'email': email});

  Future<AuthResult> emailVerify(String email, String code) async => _parse(
    await _dio.post('/auth/email/verify', data: {'email': email, 'code': code}),
  );

  Future<void> startSignup(String email) =>
      _dio.post('/auth/signup/start', data: {'email': email});

  Future<String> verifySignup(String email, String code) async {
    final response = await _dio.post(
      '/auth/signup/verify',
      data: {'email': email, 'code': code},
    );
    return response.data['grant'] as String;
  }

  Future<AuthResult> finishSignup({
    required String grant,
    required String password,
    required String name,
  }) async => _parse(
    await _dio.post(
      '/auth/signup/finish',
      data: {'grant': grant, 'password': password, 'display_name': name},
    ),
  );

  Future<AuthResult> google(String idToken) async =>
      _parse(await _dio.post('/auth/google', data: {'id_token': idToken}));

  Future<User> me() async =>
      User.fromJson((await _dio.get('/me')).data as Map<String, dynamic>);

  Future<void> logout() => _dio.post('/auth/logout');
}
