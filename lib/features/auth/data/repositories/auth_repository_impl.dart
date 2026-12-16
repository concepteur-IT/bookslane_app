import 'package:dio/dio.dart';

import 'package:bookslane_app/core/device/device_identity.dart';
import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/core/storage/token_storage.dart';
import 'package:bookslane_app/features/auth/domain/session_end_message.dart';
import 'package:bookslane_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:bookslane_app/features/auth/data/models/login_request.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';

/// Implements [AuthRepository] against the API and the device's token store.
///
/// Lives in `data/` because it depends on both — the domain layer only ever
/// sees the interface. It is also where `DioException` stops: everything above
/// gets an [AuthFailure] with a message meant for a person.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.tokenStorage,
    this.device,
  });

  final AuthRemoteDataSource remoteDataSource;
  final TokenStorage tokenStorage;

  /// Who is signing in; sent with the login so the API can enforce one device.
  final DeviceIdentity? device;

  @override
  Future<User> login({required String email, required String password}) async {
    try {
      final response = await remoteDataSource.login(
        LoginRequest(email: email, password: password, device: device),
      );

      // Persist before returning: without this the sign-in "succeeds" and
      // every later request still goes out anonymous, because AuthInterceptor
      // reads the token from here.
      await tokenStorage.saveTokens(
        accessToken: response.accessToken,
        refreshToken: response.refreshToken,
      );

      return response.user.toEntity();
    } on DioException catch (error) {
      throw _mapDioError(error, on401: 'Incorrect email or password.');
    } on FormatException {
      throw const AuthFailure(
        'The server sent something unexpected. Please try again.',
        kind: AuthFailureKind.server,
      );
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await remoteDataSource.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
    } on DioException catch (error) {
      // The API answers 400 for a wrong current password / weak new one, with
      // a message written for people — _mapDioError passes it through.
      throw _mapDioError(error, on401: 'Your session has expired.');
    }
  }

  @override
  Future<void> requestPasswordReset(String email) =>
      _guard(() => remoteDataSource.forgotPassword(email));

  @override
  Future<String> verifyResetOtp({required String email, required String otp}) =>
      _guard(() => remoteDataSource.verifyOtp(email: email, otp: otp));

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) => _guard(
    () => remoteDataSource.resetPassword(
      resetToken: resetToken,
      newPassword: newPassword,
    ),
  );

  /// Runs a signed-out call, turning transport errors into [AuthFailure].
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw _mapDioError(error, on401: 'Your request could not be verified.');
    } on FormatException {
      throw const AuthFailure(
        'The server sent something unexpected. Please try again.',
        kind: AuthFailureKind.server,
      );
    }
  }

  @override
  Future<void> logout() async {
    try {
      await remoteDataSource.logout();
    } on DioException {
      // Deliberately swallowed. A user who taps "Log out" must end up logged
      // out of this device even with no connection, or an already-dead token.
    } finally {
      await tokenStorage.clear();
    }
  }

  @override
  Future<User?> restoreSession() async {
    final token = await tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) return null;

    try {
      final user = await remoteDataSource.me();
      return user.toEntity();
    } on DioException catch (error) {
      // 401 here means even the refresh failed: the session is unrecoverable,
      // so drop the tokens and start clean.
      if (error.response?.statusCode == 401) {
        await tokenStorage.clear();
        return null;
      }
      // Offline at startup is not a reason to sign someone out — let the
      // caller decide (it keeps them on the sign-in screen for now).
      throw _mapDioError(error, on401: 'Your session has expired.');
    } on FormatException {
      await tokenStorage.clear();
      return null;
    }
  }

  AuthFailure _mapDioError(DioException error, {required String on401}) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const AuthFailure(
          'The server took too long to respond. Please try again.',
          kind: AuthFailureKind.network,
        );
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return const AuthFailure(
          'Cannot reach the server. Check your connection and try again.',
          kind: AuthFailureKind.network,
        );
      case DioExceptionType.cancel:
        return const AuthFailure('The request was cancelled.');
      case DioExceptionType.badCertificate:
        return const AuthFailure(
          'The server could not be verified.',
          kind: AuthFailureKind.network,
        );
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        final code = _errorCode(error.response?.data);
        if (status == 426 || code == AuthErrorCode.upgradeRequired) {
          return const AuthFailure(
            'Please update Bookslane to continue.',
            kind: AuthFailureKind.upgradeRequired,
          );
        }
        if (code == AuthErrorCode.sessionActiveElsewhere) {
          return const AuthFailure(
            signedInElsewhereMessage,
            kind: AuthFailureKind.activeElsewhere,
            code: AuthErrorCode.sessionActiveElsewhere,
          );
        }
        // A team member whose access is over, switched off, or whose shop is
        // closed. Fixed wording from the code, never the server's text.
        final memberMessage = switch (code) {
          AuthErrorCode.teamTrialEnded => teamTrialEndedMessage,
          AuthErrorCode.workerSuspended => workerSuspendedMessage,
          AuthErrorCode.ownerInactive => ownerInactiveMessage,
          _ => null,
        };
        if (memberMessage != null) {
          return AuthFailure(
            memberMessage,
            kind: AuthFailureKind.memberBlocked,
            code: code,
          );
        }
        if (code == AuthErrorCode.roleNotAllowed) {
          return AuthFailure(
            sessionEndMessage(code),
            kind: AuthFailureKind.roleNotAllowed,
          );
        }
        if (status == 401) {
          return AuthFailure(on401, kind: AuthFailureKind.invalidCredentials);
        }
        final message = _serverMessage(error.response?.data);
        if (status != null && status >= 500) {
          return AuthFailure(
            message ?? 'Something went wrong on our side. Please try again.',
            kind: AuthFailureKind.server,
            code: code,
          );
        }
        return AuthFailure(
          message ?? 'That request could not be completed.',
          kind: AuthFailureKind.server,
          code: code,
        );
    }
  }

  String? _errorCode(Object? body) {
    if (body is! Map) return null;
    final code = body['errorCode'];
    return code is String ? code : null;
  }

  /// NestJS puts validation problems in `message`, as a string or a list.
  String? _serverMessage(Object? body) {
    if (body is! Map) return null;
    final message = body['message'];
    if (message is String && message.isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.first.toString();
    return null;
  }
}
