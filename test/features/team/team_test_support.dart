import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/team/domain/team.dart';

/// An in-memory [TeamRepository] the tests drive.
class FakeTeamRepository implements TeamRepository {
  FakeTeamRepository({
    this.status,
    List<TeamMember> members = const [],
    this.role = 'publisher',
  }) : members = [...members];

  TeamStatus? status;
  final List<TeamMember> members;
  String role;

  /// Thrown by the next mutating call, then cleared.
  ApiFailure? failNext;
  ApiFailure? failList;

  final calls = <String>[];
  int _next = 100;

  void _maybeFail() {
    final f = failNext;
    failNext = null;
    if (f != null) throw f;
  }

  @override
  Future<TeamStatus?> fetchStatus() async => status;

  @override
  Future<List<TeamMember>> listMembers() async {
    if (failList != null) throw failList!;
    return [...members];
  }

  @override
  Future<CreatedMember> addMember({
    required String name,
    required String email,
    required String password,
  }) async {
    calls.add('add:$name:$email');
    _maybeFail();
    final m = TeamMember(
      id: '${_next++}',
      name: name,
      email: email,
      status: TeamMemberStatus.active,
    );
    members.add(m);
    status = _with(used: status!.seatsUsed + 1);
    return CreatedMember(member: m, password: password);
  }

  @override
  Future<void> suspend(String id) async {
    calls.add('suspend:$id');
    _maybeFail();
    _replace(id, TeamMemberStatus.suspended, clearSession: true);
    status = _with(used: status!.seatsUsed - 1);
  }

  @override
  Future<void> activate(String id) async {
    calls.add('activate:$id');
    _maybeFail();
    _replace(id, TeamMemberStatus.active);
    status = _with(used: status!.seatsUsed + 1);
  }

  @override
  Future<void> restore(String id) async {
    calls.add('restore:$id');
    _maybeFail();
    _replace(id, TeamMemberStatus.active);
    status = _with(used: status!.seatsUsed + 1);
  }

  @override
  Future<void> remove(String id) async {
    calls.add('remove:$id');
    _maybeFail();
    _replace(id, TeamMemberStatus.removed, clearSession: true);
  }

  @override
  Future<int> signOut(String id) async {
    calls.add('signOut:$id');
    _maybeFail();
    final had = members.firstWhere((m) => m.id == id).activeSession != null;
    _replace(
      id,
      members.firstWhere((m) => m.id == id).status,
      clearSession: true,
    );
    return had ? 1 : 0;
  }

  @override
  Future<String> resetPassword(String id, {String? password}) async {
    calls.add('reset:$id:${password ?? '-'}');
    _maybeFail();
    return password ?? 'Gen3ratedPw';
  }

  void _replace(String id, TeamMemberStatus s, {bool clearSession = false}) {
    final i = members.indexWhere((m) => m.id == id);
    final m = members[i];
    members[i] = TeamMember(
      id: m.id,
      name: m.name,
      email: m.email,
      status: s,
      activeSession: clearSession ? null : m.activeSession,
      removedAt: s == TeamMemberStatus.removed
          ? (m.removedAt ?? DateTime.utc(2027, 2, 3, 10))
          : null,
    );
  }

  TeamStatus _with({required int used}) => TeamStatus(
    role: status!.role,
    state: status!.state,
    seatsTotal: status!.seatsTotal,
    seatsUsed: used,
    trialEndsAt: status!.trialEndsAt,
    daysLeft: status!.daysLeft,
    canAddMember:
        status!.state != TeamState.ended &&
        status!.role == 'publisher' &&
        used < status!.seatsTotal,
    paidUntil: status!.paidUntil,
  );
}

TeamStatus trialStatus({
  int used = 1,
  int total = 2,
  int daysLeft = 41,
  String role = 'publisher',
}) => TeamStatus(
  role: role,
  state: TeamState.trial,
  seatsTotal: total,
  seatsUsed: used,
  trialEndsAt: DateTime.utc(2027, 3, 14, 18, 29, 59),
  daysLeft: daysLeft,
  canAddMember: role == 'publisher' && used < total,
);

TeamStatus endedStatus({int used = 0}) => TeamStatus(
  role: 'publisher',
  state: TeamState.ended,
  seatsTotal: 2,
  seatsUsed: used,
  trialEndsAt: DateTime.utc(2027, 3, 14, 18, 29, 59),
  daysLeft: 0,
  canAddMember: false,
);

TeamMember member(
  String id,
  String name, {
  TeamMemberStatus status = TeamMemberStatus.active,
  String? device,
  DateTime? since,
}) => TeamMember(
  id: id,
  name: name,
  email: '${name.toLowerCase()}@example.com',
  status: status,
  activeSession: device == null
      ? null
      : ActiveSession(
          deviceName: device,
          since: since ?? DateTime.utc(2027, 2, 1, 3, 32),
        ),
);
