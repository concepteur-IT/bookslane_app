import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/core/storage/token_storage.dart';

/// Called when the session is over and the user must sign in again.
/// [errorCode] is the API's reason (see [AuthErrorCode]), or null when it gave none.
typedef SessionEndedCallback = void Function(String? errorCode);

/// Called when the server answers 426 `UPGRADE_REQUIRED`; [minVersion] is the
/// oldest build it still accepts, when it said.
typedef UpgradeRequiredCallback = void Function(String? minVersion);

/// Attaches the bearer token to every request, and transparently refreshes it
/// when the API answers 401.
///
/// The flow, matching `app-api`'s `/v1/auth/*` contract:
///
/// 1. `onRequest` adds `Authorization: Bearer <access_token>`, except on the
///    login and refresh calls which have no token yet.
/// 2. On a 401 the API says why. If the `errorCode` says the SESSION is over
///    (replaced by another device, logged out, reused token, expired) no
///    refresh is attempted: tokens are cleared and [onSessionExpired] fires with
///    the code. A plain 401 means the access token merely expired:
/// 3. the refresh token (and the install's `device_id`) is posted to
///    [ApiEndpoints.refresh]; the API ROTATES it, so the new pair is stored
///    before the original request is replayed.
/// 4. If the server REJECTS the refresh (401/403) the session is over: tokens
///    are cleared and [onSessionExpired] fires. If the refresh merely could not
///    be completed (offline, timeout, 5xx) the user stays signed in and the
///    original error goes to the caller — a network blip must not log anyone out.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.client,
    required this.storage,
    required AppConfig config,
    this.onSessionExpired,
    this.onUpgradeRequired,
    this.deviceId,
    Dio? refreshClient,
    Map<String, String>? defaultHeaders,
  }) : // A SEPARATE client for the refresh call. Sending it through [client]
       // would run it back through this interceptor, and a failing refresh
       // would then try to refresh itself, forever.
       _refreshClient =
           refreshClient ??
           Dio(
             BaseOptions(
               baseUrl: config.apiRoot,
               connectTimeout: config.connectTimeout,
               receiveTimeout: config.receiveTimeout,
               contentType: Headers.jsonContentType,
               // Same version/platform headers as the main client, or a
               // refresh could be refused as an unknown build.
               headers: defaultHeaders,
             ),
           );

  /// The client this interceptor is installed on — used to replay a request
  /// after a refresh, so the new token gets attached on the way back through.
  final Dio client;
  final Dio _refreshClient;

  /// The separate client the refresh call goes through — exposed so a test can
  /// point it at a fake network.
  @visibleForTesting
  Dio get refreshClientForTest => _refreshClient;

  final TokenStorage storage;

  /// Fires when the session can no longer be recovered — route to sign-in.
  final SessionEndedCallback? onSessionExpired;

  /// Fires on a 426 from any request — login and refresh included.
  final UpgradeRequiredCallback? onUpgradeRequired;

  /// This install's id, sent with the refresh so the server can record it.
  final String? deviceId;

  /// The refresh in flight, if any.
  ///
  /// Five requests failing at once must trigger one refresh, not five: the
  /// API rotates the refresh token, so the last four would fail and log the
  /// user out. Everyone awaits this same future instead.
  Future<_RefreshResult>? _refreshing;

  /// Marks a request that has already been retried once, so an endlessly
  /// rejecting token can't loop.
  static const String _retriedFlag = 'auth_retried';

  /// Set on a request (`Options(extra: {skipRefreshFlag: true})`) that must never
  /// trigger a refresh — logout, where a 401 just means "already signed out".
  static const String skipRefreshFlag = 'skip_refresh';

  bool _isAuthCall(String path) =>
      path == ApiEndpoints.login || path == ApiEndpoints.refresh;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isAuthCall(options.path)) {
      final token = await storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers[AppConstants.authorizationHeader] =
            '${AppConstants.bearerPrefix}$token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    _noteUpgrade(err.response);
    final bool isUnauthorized = err.response?.statusCode == 401;
    final bool alreadyRetried = request.extra[_retriedFlag] == true;
    final bool skipRefresh = request.extra[skipRefreshFlag] == true;

    // Anything that isn't a recoverable 401 passes straight through. A 401 on
    // login means "wrong password" — that belongs to the caller, not here.
    if (!isUnauthorized ||
        alreadyRetried ||
        skipRefresh ||
        _isAuthCall(request.path)) {
      return handler.next(err);
    }

    // The API already told us the session is over: a refresh cannot help.
    final code = errorCodeOf(err.response);
    if (code != null && AuthErrorCode.sessionEnding.contains(code)) {
      await _endSession(code);
      return handler.next(err);
    }

    final result = await _refreshTokens();

    if (result.rejected) {
      await _endSession(result.errorCode);
      return handler.next(err);
    }
    if (!result.refreshed) {
      // Could not reach the server to refresh. Stay signed in; the caller
      // sees the original failure and can retry.
      return handler.next(err);
    }

    try {
      request.extra[_retriedFlag] = true;
      // Back through [_client], so onRequest attaches the *new* token.
      handler.resolve(await client.fetch<dynamic>(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  /// A 426 is not about the session: report it and let the error carry on.
  void _noteUpgrade(Response<dynamic>? response) {
    if (response?.statusCode != 426) return;
    final data = response?.data;
    final min = data is Map ? data['min_version'] : null;
    onUpgradeRequired?.call(min is String ? min : null);
  }

  Future<void> _endSession(String? errorCode) async {
    await storage.clear();
    onSessionExpired?.call(errorCode);
  }

  /// The API's `errorCode` from an error response, or null.
  @visibleForTesting
  static String? errorCodeOf(Response<dynamic>? response) {
    final data = response?.data;
    if (data is Map) {
      final code = data['errorCode'];
      if (code is String && code.isNotEmpty) return code;
    }
    return null;
  }

  /// Runs a refresh, or joins the one already running.
  Future<_RefreshResult> _refreshTokens() {
    return _refreshing ??= _performRefresh().whenComplete(() {
      _refreshing = null;
    });
  }

  Future<_RefreshResult> _performRefresh() async {
    final refreshToken = await storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return const _RefreshResult.rejected(null);
    }

    try {
      final response = await _refreshClient.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refresh_token': refreshToken, 'device_id': ?deviceId},
      );

      final data = response.data;
      if (data is! Map) return const _RefreshResult.unreachable();

      // snake_case: the API's LoginResponseDto shape.
      final access = data['access_token'];
      final refresh = data['refresh_token'];
      if (access is! String || refresh is! String) {
        return const _RefreshResult.unreachable();
      }

      // The API ROTATES the refresh token: the old one is dead (after a short
      // grace), so the new pair must be saved before anything else runs.
      await storage.saveTokens(accessToken: access, refreshToken: refresh);
      return const _RefreshResult.ok();
    } on DioException catch (error) {
      _noteUpgrade(error.response);
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        // The server looked at the token and refused it: the session is over.
        return _RefreshResult.rejected(errorCodeOf(error.response));
      }
      // Offline, timeout, 5xx, 426 … — not a verdict on the session.
      return const _RefreshResult.unreachable();
    }
  }
}

/// How a refresh attempt ended.
class _RefreshResult {
  const _RefreshResult.ok()
    : refreshed = true,
      rejected = false,
      errorCode = null;

  /// The server refused the refresh token — the session is over.
  const _RefreshResult.rejected(this.errorCode)
    : refreshed = false,
      rejected = true;

  /// The refresh could not be completed; says nothing about the session.
  const _RefreshResult.unreachable()
    : refreshed = false,
      rejected = false,
      errorCode = null;

  final bool refreshed;
  final bool rejected;
  final String? errorCode;
}
