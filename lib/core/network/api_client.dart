import 'package:dio/dio.dart';

import '../config/app_config.dart';

typedef TokenReader = String? Function();
typedef TokenWriter = Future<void> Function(String access, String refresh);
typedef TokenRefresher = Future<String?> Function(String refreshToken);

/// HTTP client for EazyConcepts Django API with JWT attach + refresh.
class ApiClient {
  ApiClient({
    Dio? dio,
    TokenReader? readAccessToken,
    TokenWriter? writeTokens,
    TokenRefresher? refreshAccessToken,
  })  : _readAccessToken = readAccessToken,
        _writeTokens = writeTokens,
        _refreshAccessToken = refreshAccessToken,
        _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.apiBaseUrl,
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Content-Type': 'application/json'},
            )) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _readAccessToken?.call();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode != 401 ||
              _refreshAccessToken == null ||
              _writeTokens == null) {
            handler.next(error);
            return;
          }
          final refresh = _pendingRefresh ??= _tryRefresh();
          final newAccess = await refresh;
          _pendingRefresh = null;
          if (newAccess == null) {
            handler.next(error);
            return;
          }
          error.requestOptions.headers['Authorization'] = 'Bearer $newAccess';
          try {
            final response = await _dio.fetch(error.requestOptions);
            handler.resolve(response);
          } catch (e) {
            handler.next(error);
          }
        },
      ),
    );
  }

  final Dio _dio;
  final TokenReader? _readAccessToken;
  final TokenWriter? _writeTokens;
  final TokenRefresher? _refreshAccessToken;
  Future<String?>? _pendingRefresh;
  String? _refreshTokenCache;

  void setRefreshToken(String? refresh) => _refreshTokenCache = refresh;

  Future<String?> _tryRefresh() async {
    final refresh = _refreshTokenCache;
    if (refresh == null || refresh.isEmpty) return null;
    return _refreshAccessToken!(refresh);
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      _dio.get<T>(path, queryParameters: queryParameters, options: options);

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Options? options,
  }) =>
      _dio.post<T>(path, data: data, options: options);

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Options? options,
  }) =>
      _dio.patch<T>(path, data: data, options: options);
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.body});

  final String message;
  final int? statusCode;
  final dynamic body;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

Never _throwFromDio(DioException e) {
  final data = e.response?.data;
  String message = e.message ?? 'Network error';
  if (e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout) {
    message =
        'Connection timed out. Check internet access and that the app can reach ${AppConfig.apiBaseUrl}.';
  } else if (e.type == DioExceptionType.connectionError) {
    message =
        'Could not reach the server at ${AppConfig.apiBaseUrl}. Check your network connection.';
  } else if (data is Map && data['detail'] != null) {
    message = data['detail'].toString();
  } else if (data is Map) {
    message = data.entries.map((e) => '${e.key}: ${e.value}').join('\n');
  }
  throw ApiException(message,
      statusCode: e.response?.statusCode, body: data);
}

extension ApiClientX on ApiClient {
  Future<Map<String, dynamic>> getJson(String path) async {
    try {
      final res = await get<dynamic>(path);
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      _throwFromDio(e);
    }
  }

  Future<List<Map<String, dynamic>>> getJsonList(String path) async {
    try {
      final res = await get<dynamic>(path);
      final data = res.data;
      final List raw;
      if (data is List) {
        raw = data;
      } else if (data is Map && data['results'] is List) {
        raw = data['results'] as List;
      } else {
        throw ApiException(
          'Expected a JSON array or paginated { results: [...] } response',
          statusCode: res.statusCode,
          body: data,
        );
      }
      return raw
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
    } on DioException catch (e) {
      _throwFromDio(e);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await post<dynamic>(path, data: body);
      if (res.data == null) return {};
      if (res.data is Map) return (res.data as Map).cast<String, dynamic>();
      return {'result': res.data};
    } on DioException catch (e) {
      _throwFromDio(e);
    }
  }

  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final res = await patch<dynamic>(path, data: body);
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      _throwFromDio(e);
    }
  }
}
