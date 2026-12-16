import 'package:dio/dio.dart';

import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/json_coerce.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  const DashboardRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  @override
  Future<DashboardSummary> fetchSummary({String? sellerId}) async {
    try {
      final response = await apiClient.dio.get<dynamic>(
        ApiEndpoints.dashboardSummary,
        queryParameters: {
          if (sellerId != null && sellerId.isNotEmpty) 'seller_id': sellerId,
        },
      );
      final json = response.data;
      if (json is! Map<String, dynamic>) throw const FormatException();

      return DashboardSummary(
        name: jsonString(json['name']).trim(),
        greeting: jsonString(json['greeting']).trim(),
        ordersToday: jsonInt(json['orders_today']),
        revenueToday: jsonDouble(json['revenue_today']),
        totalProducts: jsonInt(json['total_products']),
        copiesToday: jsonInt(json['copies_today']),
        isSellerScope: json['scope'] == 'seller',
        sellerId: json['seller_id'] == null
            ? null
            : jsonString(json['seller_id']),
        bySeller: json['by_seller'] is List
            ? [
                for (final row in json['by_seller'] as List)
                  if (row is Map<String, dynamic>) _sellerSales(row),
              ]
            : null,
      );
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiFailure(
        'The server sent something unexpected. Please try again.',
      );
    }
  }
}

SellerSales _sellerSales(Map<String, dynamic> row) => SellerSales(
  sellerId: row['seller_id'] == null ? null : jsonString(row['seller_id']),
  name: jsonString(row['name']).trim(),
  status: jsonString(row['status']),
  orders: jsonInt(row['orders']),
  copies: jsonInt(row['copies']),
  revenue: jsonDouble(row['revenue']),
  share: jsonDouble(row['share']),
);
