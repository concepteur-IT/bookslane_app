import 'package:dio/dio.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/auth_interceptor.dart';
import 'package:bookslane_app/features/auth/data/models/login_request.dart';
import 'package:bookslane_app/features/auth/data/models/login_response.dart';
import 'package:bookslane_app/features/auth/data/models/user_model.dart';

/// Talks to `/v1/auth/*`. Knows about HTTP and JSON, and nothing else.
class AuthRemoteDataSource {
  const AuthRemoteDataSource({required this.apiClient});

  final ApiClient apiClient;

  Future<LoginResponse> login(LoginRequest request) async {
    final response = await apiClient.dio.post<dynamic>(
      ApiEndpoints.login,
      data: request.toJson(),
    );

    return LoginResponse.fromJson(_asJsonObject(response.data));
  }

  /// The user behind the current access token. 401 here means the session is
  /// gone for good — `AuthInterceptor` will already have tried a refresh.
  Future<UserModel> me() async {
    final response = await apiClient.dio.get<dynamic>(ApiEndpoints.me);

    return UserModel.fromJson(_asJsonObject(response.data));
  }

  /// Replaces the signed-in account's password. 204, no body.
  ///
  /// A wrong current password is a 400 (`INVALID_CURRENT_PASSWORD`), not a 401,
  /// so it never looks like a dead session to `AuthInterceptor`.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await apiClient.dio.post<dynamic>(
      ApiEndpoints.changePassword,
      data: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }

  /// Emails a 6-digit code to a publisher account. Always succeeds for any
  /// well-formed email (the API does not reveal which are registered).
  Future<void> forgotPassword(String email) async {
    await apiClient.dio.post<dynamic>(
      ApiEndpoints.forgotPassword,
      data: {'email': email},
      options: Options(extra: {AuthInterceptor.skipRefreshFlag: true}),
    );
  }

  /// Returns the one-time `reset_token` for [resetPassword].
  Future<String> verifyOtp({required String email, required String otp}) async {
    final response = await apiClient.dio.post<dynamic>(
      ApiEndpoints.verifyOtp,
      data: {'email': email, 'otp': otp},
      options: Options(extra: {AuthInterceptor.skipRefreshFlag: true}),
    );
    final token = _asJsonObject(response.data)['reset_token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Missing reset_token.');
    }
    return token;
  }

  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {
    await apiClient.dio.post<dynamic>(
      ApiEndpoints.resetPassword,
      data: {'reset_token': resetToken, 'new_password': newPassword},
      options: Options(extra: {AuthInterceptor.skipRefreshFlag: true}),
    );
  }

  /// Server-side sign-out. Returns 204 with no body.
  ///
  /// Short timeouts, because the caller signs out locally regardless and must
  /// not make the user wait on a slow network. Never triggers a token refresh:
  /// a 401 here only means the session was already over.
  Future<void> logout() async {
    await apiClient.dio.post<dynamic>(
      ApiEndpoints.logout,
      options: Options(
        sendTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        extra: {AuthInterceptor.skipRefreshFlag: true},
      ),
    );
  }

  Map<String, dynamic> _asJsonObject(Object? body) {
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object from the API.');
    }
    return body;
  }
}
