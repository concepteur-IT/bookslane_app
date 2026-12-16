import 'package:bookslane_app/core/network/api_failure.dart';

/// One seller's share of today's sales — a row of the publisher's breakdown.
class SellerSales {
  const SellerSales({
    required this.sellerId,
    required this.name,
    required this.status,
    required this.orders,
    required this.copies,
    required this.revenue,
    required this.share,
  });

  /// Null for orders that carry no seller (placed before sellers were recorded).
  final String? sellerId;
  final String name;

  /// `owner`, `active`, `suspended`, `removed` or `unknown`. Removed members
  /// stay listed: their sales are history.
  final String status;
  final int orders;

  /// Books sold (units).
  final int copies;
  final double revenue;

  /// This seller's part of the revenue, 0–100.
  final double share;

  bool get isRemoved => status == 'removed';
  bool get isOwner => status == 'owner';
  bool get isUnknown => sellerId == null;
}

/// The Home tab's figures, from `GET /v1/dashboard/summary`.
class DashboardSummary {
  const DashboardSummary({
    required this.name,
    required this.greeting,
    required this.ordersToday,
    required this.revenueToday,
    required this.totalProducts,
    this.copiesToday = 0,
    this.isSellerScope = false,
    this.sellerId,
    this.bySeller,
  });

  final String name;

  /// "Good morning" … chosen by the server from the time in IST, so it is
  /// right whatever zone the phone is set to.
  final String greeting;
  final int ordersToday;

  /// Rupees.
  final double revenueToday;
  final int totalProducts;

  /// Books sold today (units).
  final int copiesToday;

  /// True when the figures are one person's sales — a team member's own, or a
  /// publisher who picked someone; false for the whole shop.
  final bool isSellerScope;

  /// Whose sales, when [isSellerScope].
  final String? sellerId;

  /// The breakdown that adds up to the shop total. Only the publisher, and only
  /// when not narrowed to one seller; null otherwise.
  final List<SellerSales>? bySeller;
}

/// Throws [ApiFailure] and nothing else.
abstract interface class DashboardRepository {
  /// [sellerId] (`me` or a member's id) narrows a publisher's figures to one
  /// person; a team member always gets their own whatever is passed.
  Future<DashboardSummary> fetchSummary({String? sellerId});
}
