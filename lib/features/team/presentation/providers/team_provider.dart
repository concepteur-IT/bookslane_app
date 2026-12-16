import 'package:flutter/foundation.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/team_messages.dart';

/// What an action came to: an [error] to show, or success (with the
/// [password] to hand over, for add and reset).
class TeamActionResult {
  const TeamActionResult({this.error, this.password, this.note});

  final String? error;
  final String? password;

  /// A short success line ("Asha was logged out.").
  final String? note;

  bool get ok => error == null;
}

class TeamProvider extends ChangeNotifier {
  TeamProvider(this._repository);

  final TeamRepository _repository;

  TeamStatus? _status;
  List<TeamMember> _all = const [];
  String? _error;
  bool _isLoading = false;
  final Set<String> _busy = {};
  bool _isAdding = false;
  bool _disposed = false;

  TeamStatus? get status => _status;

  /// Everyone still on the team (not removed).
  List<TeamMember> get members => [
    for (final m in _all)
      if (m.status != TeamMemberStatus.removed) m,
  ];

  /// Members the publisher removed, newest removal first. Their accounts are
  /// kept (soft delete), so the publisher can still see who they were.
  List<TeamMember> get removedMembers =>
      [
        for (final m in _all)
          if (m.status == TeamMemberStatus.removed) m,
      ]..sort(
        (a, b) => (b.removedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.removedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
  String? get error => _error;
  bool get isLoading => _isLoading;
  bool get isAdding => _isAdding;
  bool isBusy(String memberId) => _busy.contains(memberId);

  /// The Add button works: the server says a seat is free and the period is
  /// live, and nothing else is in flight.
  bool get canAdd => (_status?.canAddMember ?? false) && !_isAdding;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final results = await Future.wait([
        _repository.fetchStatus(),
        _repository.listMembers(),
      ]);
      _status = results[0] as TeamStatus?;
      _all = results[1] as List<TeamMember>;
    } on ApiFailure catch (failure) {
      _error = teamMessage(failure);
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<TeamActionResult> add({
    required String name,
    required String email,
    required String password,
  }) async {
    if (_isAdding) return const TeamActionResult();
    _isAdding = true;
    _notify();
    try {
      final created = await _repository.addMember(
        name: name.trim(),
        email: email.trim().toLowerCase(),
        password: password,
      );
      await _refresh();
      return TeamActionResult(password: created.password);
    } on ApiFailure catch (failure) {
      return TeamActionResult(error: teamMessage(failure));
    } finally {
      _isAdding = false;
      _notify();
    }
  }

  Future<TeamActionResult> suspend(TeamMember m) =>
      _act(m, () => _repository.suspend(m.id), '${m.label} was suspended.');

  Future<TeamActionResult> activate(TeamMember m) => _act(
    m,
    () => _repository.activate(m.id),
    '${m.label} can sign in again.',
  );

  /// A removed member, back on the team (same account and password).
  Future<TeamActionResult> restore(TeamMember m) => _act(
    m,
    () => _repository.restore(m.id),
    '${m.label} is back on the team.',
  );

  Future<TeamActionResult> remove(TeamMember m) =>
      _act(m, () => _repository.remove(m.id), '${m.label} was removed.');

  /// The Log out button. Succeeds quietly when they were already signed out.
  Future<TeamActionResult> signOut(TeamMember m) => _act(m, () async {
    await _repository.signOut(m.id);
  }, '${m.label} was logged out.');

  /// [password] null asks the server to generate one.
  Future<TeamActionResult> resetPassword(
    TeamMember m, {
    String? password,
  }) async {
    if (!_busy.add(m.id)) return const TeamActionResult();
    _notify();
    try {
      final next = await _repository.resetPassword(m.id, password: password);
      await _refresh();
      return TeamActionResult(password: next);
    } on ApiFailure catch (failure) {
      return TeamActionResult(error: teamMessage(failure));
    } finally {
      _busy.remove(m.id);
      _notify();
    }
  }

  Future<TeamActionResult> _act(
    TeamMember m,
    Future<void> Function() call,
    String note,
  ) async {
    if (!_busy.add(m.id)) return const TeamActionResult();
    _notify();
    try {
      await call();
      await _refresh();
      return TeamActionResult(note: note);
    } on ApiFailure catch (failure) {
      return TeamActionResult(error: teamMessage(failure));
    } finally {
      _busy.remove(m.id);
      _notify();
    }
  }

  /// Re-reads the list and the seat count after a change. A failed refresh
  /// keeps what is on screen — the action itself already succeeded.
  Future<void> _refresh() async {
    try {
      final results = await Future.wait([
        _repository.fetchStatus(),
        _repository.listMembers(),
      ]);
      _status = results[0] as TeamStatus?;
      _all = results[1] as List<TeamMember>;
    } on ApiFailure {
      // Pull-to-refresh will catch up.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
