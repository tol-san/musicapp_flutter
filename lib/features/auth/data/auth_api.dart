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

  Future<void> emailStart(String email) =>
      _dio.post('/auth/email/start', data: {'email': email});

  Future<AuthResult> emailVerify(String email, String code) async =>
      _parse(await _dio.post('/auth/email/verify',
          data: {'email': email, 'code': code}));

  Future<AuthResult> google(String idToken) async =>
      _parse(await _dio.post('/auth/google', data: {'id_token': idToken}));

  Future<User> me() async =>
      User.fromJson((await _dio.get('/me')).data as Map<String, dynamic>);

  Future<void> logout() => _dio.post('/auth/logout');
}