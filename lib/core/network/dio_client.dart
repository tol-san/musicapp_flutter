import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;

import '../config/env.dart';
import '../storage/token_storage.dart';

final tokenStorageProvider = Provider((_) => TokenStorage());

/// Set by the auth controller; called when any request returns 401.
final unauthorizedCallbackProvider = StateProvider<void Function()?>(
  (_) => null,
);

class SessionRequests {
  int generation = 0;
  int? rejected;
  final active = <CancelToken>{};
  void reset() {
    generation++;
    for (final token in active.toList()) {
      token.cancel('Session changed');
    }
    active.clear();
  }
}

final sessionRequestsProvider = Provider((_) => SessionRequests());

bool temporaryFailure(Object error) {
  if (error is! DioException) return false;
  final status = error.response?.statusCode;
  return status == 408 ||
      status == 429 ||
      (status != null && status >= 500) ||
      const {
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      }.contains(error.type);
}

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    ),
  );
  final storage = ref.read(tokenStorageProvider);

  final sessions = ref.read(sessionRequestsProvider);
  ref.onDispose(() => dio.close(force: true));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (o, h) async {
        final generation = sessions.generation;
        try {
          final t = await storage.read();
          if (generation != sessions.generation) {
            h.reject(
              DioException(requestOptions: o, type: DioExceptionType.cancel),
            );
            return;
          }
          if (t != null) {
            o.headers['Authorization'] = 'Bearer $t';
            o.extra['sessionGeneration'] = generation;
            if (!o.path.startsWith('/auth/')) {
              final cancel = o.cancelToken ??= CancelToken();
              sessions.active.add(cancel);
            }
          }
          h.next(o);
        } catch (error) {
          h.reject(DioException(requestOptions: o, error: error));
        }
      },
      onResponse: (r, h) {
        sessions.active.remove(r.requestOptions.cancelToken);
        h.next(r);
      },
      onError: (e, h) async {
        final request = e.requestOptions;
        sessions.active.remove(request.cancelToken);
        final generation = request.extra['sessionGeneration'];
        if (e.response?.statusCode == 401 &&
            !request.path.startsWith('/auth/') &&
            generation == sessions.generation) {
          String? token;
          try {
            token = await storage.read();
          } catch (_) {}
          if (token != null &&
              request.headers['Authorization'] == 'Bearer $token' &&
              generation == sessions.generation &&
              sessions.rejected != generation &&
              ref.mounted) {
            sessions.rejected = sessions.generation;
            ref.read(unauthorizedCallbackProvider)?.call();
          }
        }
        h.next(e);
      },
    ),
  );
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
