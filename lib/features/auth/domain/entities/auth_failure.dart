/// A sign-in problem, already phrased for a human.
///
/// The data layer catches `DioException` and throws one of these instead, so
/// no widget ever has to know what a status code is — it just shows
/// [message].
class AuthFailure implements Exception {
  const AuthFailure(
    this.message, {
    this.kind = AuthFailureKind.unknown,
    this.code,
  });

  /// Safe to put in front of the user.
  final String message;

  final AuthFailureKind kind;

  /// The API's `errorCode` (e.g. `OTP_EXPIRED`), when it sent one. Screens may
  /// switch on it; the message is already fit to show.
  final String? code;

  @override
  String toString() => 'AuthFailure(${kind.name}): $message';
}

enum AuthFailureKind {
  /// Wrong email or password — a 401 from `/auth/login`.
  invalidCredentials,

  /// The server could not be reached, or took too long.
  network,

  /// The account's role may not use the app (403 `ROLE_NOT_ALLOWED`).
  roleNotAllowed,

  /// The account is already signed in on another device (409
  /// `SESSION_ACTIVE_ELSEWHERE`); this sign-in was refused.
  activeElsewhere,

  /// A team member who may not sign in right now: their shop's free period is
  /// over, the owner turned them off, or the shop's account is closed. The
  /// message says whom to ask; there is nothing to retry.
  memberBlocked,

  /// This build is older than the server's minimum (426). The app shows the
  /// full-screen update page, so callers should not also show an error.
  upgradeRequired,

  /// The server answered, but not with something we can use.
  server,

  unknown,
}
