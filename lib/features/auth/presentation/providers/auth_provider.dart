import 'package:flutter/foundation.dart';

import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';

/// Whether anyone is signed in.
enum AuthStatus {
  /// Startup: the stored token has not been checked yet. The splash screen
  /// stays up while this is the case.
  unknown,

  authenticated,
  unauthenticated,
}

/// The single source of truth for "is someone signed in, and who".
///
/// Widgets never call the repository directly — they read this, and the whole
/// app reacts to one status change. That is what makes the redirects work in
/// both directions without any screen pushing routes at another screen.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository);

  final AuthRepository _repository;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  bool _isSubmitting = false;
  bool _signingOut = false;
  bool _sessionEnded = false;
  String? _sessionEndCode;
  bool _sessionEndWasMember = false;
  String? _rememberedEmail;

  AuthStatus get status => _status;

  /// The signed-in user, or null when [status] is not
  /// [AuthStatus.authenticated].
  User? get user => _user;

  /// True while a sign-in or sign-out request is in flight — the button shows
  /// a spinner and ignores taps.
  bool get isSubmitting => _isSubmitting;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// True when the session was ended on the user (another device, expiry, a
  /// revoked token …) and they have not been told yet. False after a deliberate
  /// sign-out, a fresh sign-in, or [acknowledgeSessionEnd].
  bool get sessionEnded => _sessionEnded;

  /// The API's `errorCode` for [sessionEnded] (e.g. `SESSION_REPLACED`), or null
  /// when it gave none.
  String? get sessionEndCode => _sessionEndCode;

  /// Whether the account whose session ended was a team member's — the message
  /// then says to ask the shop owner.
  bool get sessionEndWasMember => _sessionEndWasMember;

  /// The email of the account whose session was ended, to prefill the login
  /// form. Null after a deliberate sign-out: the next person on a shared device
  /// should not see it.
  String? get rememberedEmail => _rememberedEmail;

  /// Call once the login screen has shown the reason.
  void acknowledgeSessionEnd() {
    if (!_sessionEnded) return;
    _sessionEnded = false;
    _sessionEndCode = null;
    notifyListeners();
  }

  /// Decides the opening screen. Called once, from `main`.
  ///
  /// Never throws: a failure at startup simply means "not signed in", because
  /// there is no screen yet on which to show an error.
  Future<void> bootstrap() async {
    try {
      final user = await _repository.restoreSession();
      _setSession(user);
    } on AuthFailure {
      // Offline, or the server is down. Sign-in will report it properly.
      _setSession(null);
    }
  }

  /// Signs in.
  ///
  /// Throws [AuthFailure] with a message for the user; the caller catches it
  /// and shows a toast. On success [status] flips and the gate swaps screens —
  /// the caller does not navigate.
  Future<void> login({required String email, required String password}) async {
    if (_isSubmitting) return; // guards a double tap
    _setSubmitting(true);

    try {
      final user = await _repository.login(email: email, password: password);
      _sessionEnded = false;
      _sessionEndCode = null;
      _rememberedEmail = null;
      _setSession(user);
    } finally {
      // finally, not a success-only path: the button must come back even when
      // the credentials were wrong.
      _setSubmitting(false);
    }
  }

  /// Changes the password. Throws [AuthFailure] (message ready to show).
  ///
  /// On success the "must change" flag drops, [AuthGate] moves on to the
  /// dashboard by itself, and the session stays signed in.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isSubmitting) return;
    _setSubmitting(true);
    try {
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      final current = _user;
      if (current != null) {
        _user = current.copyWith(mustChangePassword: false);
        notifyListeners();
      }
    } finally {
      _setSubmitting(false);
    }
  }

  // Forgot password. Signed-out, so none of this touches [status]; each call
  // throws [AuthFailure] with a message fit to show.
  Future<void> requestPasswordReset(String email) =>
      _repository.requestPasswordReset(email);

  Future<String> verifyResetOtp({required String email, required String otp}) =>
      _repository.verifyResetOtp(email: email, otp: otp);

  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) => _repository.resetPassword(
    resetToken: resetToken,
    newPassword: newPassword,
  );

  /// Signs out. Always ends unauthenticated, even if the API call fails.
  Future<void> logout() async {
    if (_isSubmitting) return;
    _setSubmitting(true);
    // A deliberate sign-out is not "the session was ended on us".
    _signingOut = true;

    try {
      await _repository.logout();
    } finally {
      _sessionEnded = false;
      _sessionEndCode = null;
      _rememberedEmail = null;
      _signingOut = false;
      _setSession(null);
      _setSubmitting(false);
    }
  }

  /// Called by the network layer when the session is over: a refresh was
  /// refused, or the API said so ([errorCode], e.g. `SESSION_REPLACED`).
  void onSessionExpired([String? errorCode]) {
    if (_signingOut || _status == AuthStatus.unauthenticated) return;
    _sessionEnded = true;
    _sessionEndCode = errorCode;
    _sessionEndWasMember = _user?.isMember ?? false;
    _rememberedEmail = _user?.email;
    _setSession(null);
  }

  void _setSession(User? user) {
    _user = user;
    _status = user == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    notifyListeners();
  }

  void _setSubmitting(bool value) {
    if (_isSubmitting == value) return;
    _isSubmitting = value;
    notifyListeners();
  }
}
