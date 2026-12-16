/// The publisher's free team (R1.1). Domain layer: no JSON, no Dio.
library;

/// Where the publisher's free team period stands.
enum TeamState { trial, subscribed, ended }

/// `team` from `GET /v1/auth/me`, plus who is asking.
class TeamStatus {
  const TeamStatus({
    required this.role,
    required this.state,
    required this.seatsTotal,
    required this.seatsUsed,
    required this.trialEndsAt,
    required this.daysLeft,
    required this.canAddMember,
    this.paidUntil,
  });

  /// `publisher` or `worker`. Only a publisher manages the team.
  final String role;
  final TeamState state;
  final int seatsTotal;
  final int seatsUsed;

  /// End of the free period, as an instant (UTC).
  final DateTime trialEndsAt;

  /// Whole IST days left; 0 on the last day and once ended.
  final int daysLeft;
  final DateTime? paidUntil;

  /// Server's answer: period live, a seat free, and you are the publisher.
  final bool canAddMember;

  bool get isPublisher => role == 'publisher';
  bool get isEnded => state == TeamState.ended;
  bool get isFull => seatsUsed >= seatsTotal;
}

enum TeamMemberStatus { invited, active, suspended, removed }

/// The phone a member is signed in on right now.
class ActiveSession {
  const ActiveSession({required this.deviceName, required this.since});

  final String? deviceName;
  final DateTime since;
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    this.activeSession,
    this.removedAt,
  });

  final String id;
  final String name;

  /// A removed member keeps their email (the account is switched off, not
  /// erased); only an old server sends none.
  final String? email;

  /// When the publisher removed them. Null unless [status] is removed.
  final DateTime? removedAt;
  final TeamMemberStatus status;

  /// Non-null while signed in — show the Log out button then.
  final ActiveSession? activeSession;

  /// What to call them on screen.
  String get label => name.isNotEmpty ? name : (email ?? 'Team member');
}

/// A member just created, with the password to hand over. The server never
/// returns a password again, so the app shows it once.
class CreatedMember {
  const CreatedMember({required this.member, required this.password});

  final TeamMember member;

  /// What the publisher typed, or what the server generated.
  final String password;
}

/// Throws `ApiFailure` and nothing else (`error.errorCode` says why).
abstract interface class TeamRepository {
  /// Null when the server has the team feature off.
  Future<TeamStatus?> fetchStatus();

  Future<List<TeamMember>> listMembers();

  Future<CreatedMember> addMember({
    required String name,
    required String email,
    required String password,
  });

  Future<void> suspend(String id);
  Future<void> activate(String id);

  /// Brings a removed member back: the same account and password, a seat
  /// again. Needs a live period and a free seat.
  Future<void> restore(String id);
  Future<void> remove(String id);

  /// Ends the member's session so they can sign in on another phone.
  /// Returns how many sessions were ended (0 = they were not signed in).
  Future<int> signOut(String id);

  /// Sets a new password; returns the one to hand over (the typed one, or the
  /// server's when [password] is null).
  Future<String> resetPassword(String id, {String? password});
}
