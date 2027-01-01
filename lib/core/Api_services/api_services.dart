import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:roboo/features/auth/presentation/views/login/view/login_screen.dart';
import '../device/device_identity.dart';
import '../session/session_store.dart';
import '../utils/cache_helper.dart';
import '../utils/constats.dart';
import 'app_gate_interceptor.dart';
import 'auth_interceptor.dart';
import 'request_log_filter.dart';
import 'urls.dart';

class ApiServices {
  final Dio _dio;
  final SessionStore _session;
  final DeviceIdentity? _deviceIdentity;

  /// Sent on every request: the API binds an account to one phone by it.
  static const String deviceIdHeader = 'X-Device-Id';

  /// Uploads carry an image, so they get a longer window than an ordinary
  /// request before the app gives up on them.
  static const Duration _uploadSendTimeout = Duration(seconds: 60);

  /// [logRequests] defaults to debug builds only: request bodies carry
  /// passwords and OTP codes, and the device log is readable on many phones.
  ///
  /// [gate] reacts to app-wide answers (maintenance, a device or profile
  /// block); without one those errors only reach the caller.
  ApiServices(
    this._dio,
    this._session, {
    bool logRequests = kDebugMode,
    DeviceIdentity? deviceIdentity,
    AppGateHandler? gate,
  }) : _deviceIdentity = deviceIdentity {
    _dio.options.baseUrl = Urls.baseUrl;
    // Dio applies no timeout of its own: without these a stalled request hangs
    // forever behind a spinner with nothing the user can act on. The receive
    // window is deliberately generous — course detail has been observed taking
    // over 13s — so this only trips on a genuinely dead request, and
    // `ErrorHandler` already turns each timeout into a translated message.
    _dio.options.connectTimeout = const Duration(seconds: 15);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
    _dio.options.sendTimeout = const Duration(seconds: 30);
    if (logRequests) {
      _dio.interceptors.add(
        PrettyDioLogger(
          // Never log headers: they carry the bearer token.
          requestHeader: false,
          requestBody: true,
          responseBody: true,
          responseHeader: false,
          error: true,
          request: true,
          compact: true,
          maxWidth: 50,
          filter: (options, args) =>
              mayLog(options.path, isAnswer: args.isResponse),
        ),
      );
    }
    if (gate != null) _dio.interceptors.add(AppGateInterceptor(gate));
    _dio.interceptors.add(
      AuthInterceptor(
        clearSession: _session.clear,
        currentToken: () => _session.token,
        onUnauthorized: () {
          navigatorKey.currentState?.pushNamedAndRemoveUntil(
            LoginScreen.routeName,
            (route) => false,
          );
        },
      ),
    );
  }

  String _getLatestLanguageCode() {
    final cachedLang = CacheHelper.getData(key: "LOCALE");

    return cachedLang?.toString() ?? 'en';
  }

  Future<Map<String, String>> _headers({bool isMultipart = false}) async {
    final token = _session.token;

    final String languageCode = _getLatestLanguageCode();

    final Map<String, String> headers = {
      "Accept": 'application/json',
      "Accept-Charset": "application/json",
      "Accept-Language": languageCode,
    };

    if (!isMultipart) {
      headers['Content-Type'] = 'application/json';
    }

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    final identity = _deviceIdentity;
    if (identity != null) {
      headers[deviceIdHeader] = identity.current ?? await identity.load();
    }
    return headers;
  }

  Future<Response> get({required String endPoint}) async {
    return _dio.get(endPoint, options: Options(headers: await _headers()));
  }

  /// [receiveTimeout] replaces the default for a request the server is known to
  /// take long over.
  Future<Response> post({
    required String endPoint,
    required dynamic data,
    Duration? receiveTimeout,
  }) async {
    return _dio.post(
      endPoint,
      data: data,
      options: Options(
        headers: await _headers(),
        receiveTimeout: receiveTimeout,
      ),
    );
  }

  Future<Response> postFormData({
    required String endPoint,
    required FormData data,
  }) async {
    return _dio.post(
      endPoint,
      data: data,
      options: Options(
        headers: await _headers(isMultipart: true),
        sendTimeout: _uploadSendTimeout,
      ),
    );
  }

  Future<Response> put({
    required String endPoint,
    required dynamic data,
  }) async {
    return _dio.put(
      endPoint,
      data: data,
      options: Options(headers: await _headers()),
    );
  }

  Future<Response> delete({required String endPoint}) async {
    return _dio.delete(endPoint, options: Options(headers: await _headers()));
  }
}
