import 'package:dio/dio.dart';

import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/json_coerce.dart';
import 'package:bookslane_app/features/team/domain/team.dart';

/// `/v1/workers` and the `team` block of `/v1/auth/me`. Small enough that the
/// wire format, the calls and the error mapping live in one file.
class TeamRepositoryImpl implements TeamRepository {
  const TeamRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  @override
  Future<TeamStatus?> fetchStatus() => _guard(() async {
    final response = await apiClient.dio.get<dynamic>(ApiEndpoints.me);
    return parseTeamStatus(response.data);
  });

  @override
  Future<List<TeamMember>> listMembers() => _guard(() async {
    final response = await apiClient.dio.get<dynamic>(ApiEndpoints.workers);
    final body = response.data;
    final rows = body is Map ? body['data'] : null;
    if (rows is! List) throw const FormatException();
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) parseTeamMember(row),
    ];
  });

  @override
  Future<CreatedMember> addMember({
    required String name,
    required String email,
    required String password,
  }) => _guard(() async {
    final response = await apiClient.dio.post<dynamic>(
      ApiEndpoints.workers,
      data: {'name': name, 'email': email, 'password': password},
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['worker'] is! Map<String, dynamic>) {
      throw const FormatException();
    }
    final generated = jsonString(body['generated_password']);
    return CreatedMember(
      member: parseTeamMember(body['worker'] as Map<String, dynamic>),
      password: generated.isNotEmpty ? generated : password,
    );
  });

  @override
  Future<void> suspend(String id) =>
      _guard(() => apiClient.dio.post<dynamic>(ApiEndpoints.workerSuspend(id)));

  @override
  Future<void> restore(String id) =>
      _guard(() => apiClient.dio.post<dynamic>(ApiEndpoints.workerRestore(id)));

  @override
  Future<void> activate(String id) => _guard(
    () => apiClient.dio.post<dynamic>(ApiEndpoints.workerActivate(id)),
  );

  @override
  Future<void> remove(String id) =>
      _guard(() => apiClient.dio.delete<dynamic>(ApiEndpoints.worker(id)));

  @override
  Future<int> signOut(String id) => _guard(() async {
    final response = await apiClient.dio.post<dynamic>(
      ApiEndpoints.workerSignOut(id),
    );
    final body = response.data;
    return body is Map ? jsonInt(body['sessions_ended']) : 0;
  });

  @override
  Future<String> resetPassword(String id, {String? password}) =>
      _guard(() async {
        final response = await apiClient.dio.post<dynamic>(
          ApiEndpoints.workerResetPassword(id),
          data: {'password': ?password},
        );
        final body = response.data;
        final generated = body is Map
            ? jsonString(body['generated_password'])
            : '';
        return generated.isNotEmpty ? generated : (password ?? '');
      });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiFailure(
        'The server sent something unexpected. Please try again.',
      );
    }
  }
}

/// Reads `team` out of `GET /v1/auth/me`. Null when the server sends none
/// (feature off) — and an unknown `state` counts as ended, the safe reading.
TeamStatus? parseTeamStatus(Object? json) {
  if (json is! Map) return null;
  final team = json['team'];
  if (team is! Map) return null;
  final ends = DateTime.tryParse(jsonString(team['trial_ends_at']));
  final paid = DateTime.tryParse(jsonString(team['paid_until']));
  return TeamStatus(
    role: jsonString(json['role']),
    state: switch (jsonString(team['state'])) {
      'trial' => TeamState.trial,
      'subscribed' => TeamState.subscribed,
      _ => TeamState.ended,
    },
    seatsTotal: jsonInt(team['seats_total']),
    seatsUsed: jsonInt(team['seats_used']),
    trialEndsAt: (ends ?? DateTime.now()).toUtc(),
    daysLeft: jsonInt(team['days_left']),
    paidUntil: paid?.toUtc(),
    canAddMember: team['can_add_member'] == true,
  );
}

TeamMember parseTeamMember(Map<String, dynamic> json) {
  final session = json['active_session'];
  final email = jsonString(json['email']).trim();
  return TeamMember(
    id: jsonString(json['id']),
    name: jsonString(json['name']).trim(),
    email: email.isEmpty ? null : email,
    status: switch (jsonString(json['status'])) {
      'invited' => TeamMemberStatus.invited,
      'active' => TeamMemberStatus.active,
      'suspended' => TeamMemberStatus.suspended,
      _ => TeamMemberStatus.removed,
    },
    removedAt: DateTime.tryParse(jsonString(json['removed_at']))?.toUtc(),
    activeSession: session is Map
        ? ActiveSession(
            deviceName: jsonString(session['device_name']).trim().isEmpty
                ? null
                : jsonString(session['device_name']).trim(),
            since:
                DateTime.tryParse(jsonString(session['since']))?.toUtc() ??
                DateTime.now().toUtc(),
          )
        : null,
  );
}
