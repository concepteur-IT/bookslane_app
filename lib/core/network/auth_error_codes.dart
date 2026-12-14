/// `errorCode` values the API's auth layer answers with. The app switches on
/// these strings, never on the message text (see docs/app-auth-flow.md).
abstract final class AuthErrorCode {
  /// Another device signed in and displaced this session.
  static const String sessionReplaced = 'SESSION_REPLACED';

  /// Sign-in refused: the account is already signed in on another device
  /// (HTTP 409). Not a session-ending code: there is no session to end here.
  static const String sessionActiveElsewhere = 'SESSION_ACTIVE_ELSEWHERE';

  /// This session was logged out or revoked.
  static const String sessionEnded = 'SESSION_ENDED';

  /// A copied refresh token was replayed; the server revoked the session.
  static const String refreshReused = 'REFRESH_REUSED';

  /// The session lived past its lifetime.
  static const String sessionExpired = 'SESSION_EXPIRED';

  /// The token carries no session (minted before sessions existed).
  static const String sessionRequired = 'SESSION_REQUIRED';

  /// The account's role may not use the app (HTTP 403).
  static const String roleNotAllowed = 'ROLE_NOT_ALLOWED';

  /// This build is older than the server's minimum (HTTP 426).
  static const String upgradeRequired = 'UPGRADE_REQUIRED';

  /// After any of these the session is over for good: refreshing cannot help,
  /// the user has to sign in again.
  static const Set<String> sessionEnding = {
    sessionReplaced,
    sessionEnded,
    refreshReused,
    sessionExpired,
    sessionRequired,
  };
}
