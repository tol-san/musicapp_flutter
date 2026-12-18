import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import '../config/env.dart';
import '../storage/token_storage.dart';

final tokenStorageProvider = Provider((_) => TokenStorage());

/// Set by the auth controller; called when any request returns 401.
final unauthorizedCallbackProvider = StateProvider<void Function()?>((_) => null);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    baseUrl: Env.apiUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 20),
  ));
  final storage = ref.read(tokenStorageProvider);

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (o, h) async {
      final t = await storage.read();
      if (t != null) o.headers['Authorization'] = 'Bearer $t';
      h.next(o);
    },
    onError: (e, h) {
      final isAuthCall = e.requestOptions.path.startsWith('/auth/');
      if (e.response?.statusCode == 401 && !isAuthCall) {
        ref.read(unauthorizedCallbackProvider)?.call();
      }
      h.next(e);
    },
  ));
  return dio;
});

/// Turns {"error": "..."} into a readable message.
String apiError(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d['error'] is String) return d['error'] as String;
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout) {
      return 'Cannot reach server';
    }
  }
  return 'Something went wrong';
}
