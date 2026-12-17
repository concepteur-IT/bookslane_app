import 'package:dio/dio.dart';

import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/json_coerce.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';

class CatalogueActivityRepositoryImpl implements CatalogueActivityRepository {
  const CatalogueActivityRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  @override
  Future<CatalogueChangePage> fetch({
    int page = 1,
    String? actorId,
    String? source,
  }) async {
    try {
      final response = await apiClient.dio.get<dynamic>(
        ApiEndpoints.catalogueChanges,
        queryParameters: {
          'page': page,
          'limit': 20,
          'actor_id': ?actorId,
          'source': ?source,
        },
      );
      return parseCatalogueChanges(response.data);
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiFailure(
        'The server sent something unexpected. Please try again.',
      );
    }
  }
}

CatalogueChangePage parseCatalogueChanges(Object? body) {
  if (body is! Map || body['data'] is! List) throw const FormatException();
  final pagination = body['pagination'];
  return CatalogueChangePage(
    changes: [
      for (final row in body['data'] as List)
        if (row is Map<String, dynamic>) parseCatalogueChange(row),
    ],
    page: pagination is Map ? jsonInt(pagination['page']) : 1,
    pageCount: pagination is Map ? jsonInt(pagination['total_pages']) : 1,
  );
}

CatalogueChange parseCatalogueChange(Map<String, dynamic> row) {
  final actor = row['actor'];
  final device = row['device'];
  final changes = row['changes'];
  return CatalogueChange(
    id: jsonString(row['id']),
    source: jsonString(row['source']),
    title: jsonString(row['title']).trim(),
    action: jsonString(row['action']),
    author: jsonString(row['author']).trim().isEmpty
        ? null
        : jsonString(row['author']).trim(),
    fields: changes is Map ? _fieldLines(changes) : const [],
    actorName: actor is Map ? jsonString(actor['name']).trim() : '',
    actorRole: actor is Map ? jsonString(actor['role']) : '',
    deviceName: device is Map && jsonString(device['name']).trim().isNotEmpty
        ? jsonString(device['name']).trim()
        : null,
    outcome: jsonString(row['outcome']),
    at: DateTime.tryParse(jsonString(row['created_at'])) ?? DateTime.now(),
  );
}

/// `{price: {from: 250, to: 299}, cover: {replaced: true}}` →
/// `["Price: 250 → 299", "Cover: replaced"]`.
List<String> _fieldLines(Map<dynamic, dynamic> changes) {
  final lines = <String>[];
  changes.forEach((key, value) {
    final label = _label(key.toString());
    if (value is Map && value.containsKey('from') && value.containsKey('to')) {
      lines.add('$label: ${_show(value['from'])} → ${_show(value['to'])}');
    } else if (value is Map && value['replaced'] == true) {
      lines.add('$label: replaced');
    } else {
      lines.add('$label: ${_show(value)}');
    }
  });
  return lines;
}

String _show(Object? v) {
  if (v == null) return '—';
  final s = v.toString();
  return s.isEmpty ? '—' : s;
}

String _label(String key) {
  final words = key.replaceAll('_', ' ').trim();
  return words.isEmpty ? key : words[0].toUpperCase() + words.substring(1);
}
