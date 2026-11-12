import 'package:bookslane_app/features/auth/domain/entities/user.dart';

/// What the app can do with authentication, stated without reference to HTTP,
/// JSON or storage — those are the data layer's business.
///
/// The presentation layer depends on this, never on the implementation, so a
/// screen can be tested against a fake in a few lines.
///
/// Every method throws [AuthFailure] and nothing else: callers show
/// `failure.message` and never inspect status codes.
abstract interface class AuthRepository {
  /// Signs in and persists the session.
  ///
  /// Returns the signed-in [User]. The token pair is stored on the way through
  /// rather than returned: nothing above this layer should be handling tokens.
  Future<User> login({required String email, required String password});

  /// Changes the signed-in user's password. The session stays valid.
  ///
  /// Throws [AuthFailure] with a ready-to-show message (wrong current
  /// password, weak new password, offline…).
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Forgot password, step 1: emails a 6-digit code (valid 10 minutes).
  Future<void> requestPasswordReset(String email);

  /// Step 2: checks the code; returns a one-time token for [resetPassword].
  Future<String> verifyResetOtp({required String email, required String otp});

  /// Step 3: sets the new password. The account is signed out everywhere.
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  });

  /// Ends the session.
  ///
  /// Tells the API first, then clears the local tokens — and clears them even
  /// if the API call fails, so a user can always get out.
  Future<void> logout();

  /// The user for the stored token, or `null` when there is no usable session.
  ///
  /// Called once at startup to decide which screen to open. An expired access
  /// token is refreshed transparently by `AuthInterceptor`; only when that
  /// fails too does this return `null`.
  Future<User?> restoreSession();
}
