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

  // --- Free team (R1.1) — see bookslane-api docs/app-workers-flow.md ---------

  /// The publisher's free period ended and no subscription is recorded.
  static const String teamTrialEnded = 'TEAM_TRIAL_ENDED';

  /// Both free seats are taken.
  static const String seatLimit = 'SEAT_LIMIT';

  /// The email already belongs to another account.
  static const String emailInUse = 'EMAIL_IN_USE';

  /// The member's access was turned off by the shop owner.
  static const String workerSuspended = 'WORKER_SUSPENDED';

  /// The shop owner's own account is not active.
  static const String ownerInactive = 'OWNER_INACTIVE';

  /// The server has the team feature switched off.
  static const String teamDisabled = 'TEAM_DISABLED';

  /// No such team member (or not one of yours).
  static const String workerNotFound = 'WORKER_NOT_FOUND';

  /// The password is too weak (8–72 characters with a letter and a number).
  static const String weakPassword = 'WEAK_PASSWORD';

  /// After any of these the session is over for good: refreshing cannot help,
  /// the user has to sign in again.
  static const Set<String> sessionEnding = {
    sessionReplaced,
    sessionEnded,
    refreshReused,
    sessionExpired,
    sessionRequired,
    // A team member whose access ended mid-session: nothing to refresh.
    teamTrialEnded,
    workerSuspended,
  };
}
