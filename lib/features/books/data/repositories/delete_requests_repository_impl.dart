import 'package:dio/dio.dart';

import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/json_coerce.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';

class DeleteRequestsRepositoryImpl implements DeleteRequestsRepository {
  const DeleteRequestsRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  Future<T> _call<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiFailure(
        'The server sent something unexpected. Please try again.',
      );
    }
  }

  @override
  Future<void> ask(String bookId) => _call(
    () => apiClient.dio.post<dynamic>(ApiEndpoints.bookDeleteRequest(bookId)),
  );

  @override
  Future<DeleteRequestList> list() => _call(() async {
    final response = await apiClient.dio.get<dynamic>(
      ApiEndpoints.bookDeleteRequests,
      queryParameters: const {'status': 'all'},
    );
    return parseDeleteRequests(response.data);
  });

  @override
  Future<void> approve(String requestId) => _call(
    () => apiClient.dio.post<dynamic>(
      ApiEndpoints.bookDeleteRequestApprove(requestId),
    ),
  );

  @override
  Future<void> cancel(String requestId) => _call(
    () => apiClient.dio.post<dynamic>(
      ApiEndpoints.bookDeleteRequestCancel(requestId),
    ),
  );
}

DeleteRequestList parseDeleteRequests(Object? body) {
  if (body is! Map || body['data'] is! List) throw const FormatException();
  final requests = [
    for (final row in body['data'] as List)
      if (row is Map<String, dynamic>) parseDeleteRequest(row),
  ];
  return DeleteRequestList(
    requests: requests,
    pendingCount: body['pending_count'] == null
        ? requests.where((r) => r.isPending).length
        : jsonInt(body['pending_count']),
  );
}

DeleteRequest parseDeleteRequest(Map<String, dynamic> row) {
  final by = row['requested_by'];
  final decidedBy = row['decided_by'];
  String? text(Object? v) {
    final s = jsonString(v).trim();
    return s.isEmpty ? null : s;
  }

  return DeleteRequest(
    id: jsonString(row['id']),
    bookId: jsonString(row['book_id']),
    title: jsonString(row['title']).trim(),
    author: text(row['author']),
    isbn: text(row['isbn']),
    quantity: jsonInt(row['quantity']),
    status: switch (jsonString(row['status'])) {
      'approved' => DeleteRequestStatus.approved,
      'cancelled' => DeleteRequestStatus.cancelled,
      _ => DeleteRequestStatus.pending,
    },
    requestedByName: by is Map ? jsonString(by['name']).trim() : '',
    requestedDeviceName: text(row['requested_device_name']),
    requestedAt:
        DateTime.tryParse(jsonString(row['requested_at'])) ?? DateTime.now(),
    decidedByName: decidedBy is Map ? text(decidedBy['name']) : null,
    decidedAt: DateTime.tryParse(jsonString(row['decided_at'])),
  );
}
