import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:bookslane_app/features/orders/domain/entities/order_record.dart';
import 'package:bookslane_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:bookslane_app/features/orders/presentation/pages/orders_page.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';

class _Orders implements OrdersRepository {
  final queries = <Map<String, dynamic>>[];
  @override
  dynamic noSuchMethod(Invocation i) {
    final filters = i.namedArguments[#filters];
    queries.add({
      'call': i.memberName.toString(),
      'args': filters is OrderFilters ? filters.toQuery() : <String, dynamic>{},
    });
    return Future.value(
      OrderPage(
        items: const [],
        page: 1,
        limit: 20,
        total: 0,
        totalPages: 1,
        hasNext: false,
      ),
    );
  }
}

class _Dash implements DashboardRepository {
  @override
  Future<DashboardSummary> fetchSummary({String? sellerId}) async =>
      const DashboardSummary(
        name: 'x',
        greeting: 'g',
        ordersToday: 0,
        revenueToday: 0,
        totalProducts: 0,
      );
}

void main() {
  testWidgets(
    'the Orders tab opens without an error, and asks for the orders once',
    (tester) async {
      final repo = _Orders();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrdersRepository>.value(value: repo),
            ChangeNotifierProvider(
              create: (_) => SellerFilterController(_Dash(), enabled: true),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: OrdersPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final fetches = repo.queries
          .where((q) => q['call'].contains('fetchOrders'))
          .length;
      expect(fetches, 1, reason: 'one load on opening, not two');
    },
  );

  testWidgets(
    'choosing a team member on the shared filter reloads the orders for them',
    (tester) async {
      final repo = _Orders();
      final seller = SellerFilterController(_Dash(), enabled: true)
        ..updateFrom(const [
          SellerSales(
            sellerId: '5',
            name: 'Me',
            status: 'owner',
            orders: 0,
            copies: 0,
            revenue: 0,
            share: 0,
          ),
          SellerSales(
            sellerId: '11',
            name: 'Asha',
            status: 'active',
            orders: 0,
            copies: 0,
            revenue: 0,
            share: 0,
          ),
        ]);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrdersRepository>.value(value: repo),
            ChangeNotifierProvider.value(value: seller),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: OrdersPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      seller.select('11');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final last = repo.queries.lastWhere(
        (q) => q['call'].contains('fetchOrders'),
      );
      expect((last['args'] as Map)['seller_id'], '11');
    },
  );

  testWidgets('the Orders search box has the ISBN scan icon', (tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrdersRepository>.value(value: _Orders()),
          ChangeNotifierProvider(
            create: (_) => SellerFilterController(_Dash(), enabled: true),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: OrdersPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('search-scan')), findsOneWidget);
  });
}
