import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/storage/token_storage.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/books/data/models/book_model.dart';
import 'package:bookslane_app/features/books/presentation/widgets/book_card.dart';
import 'package:bookslane_app/features/dashboard/data/dashboard_repository_impl.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:bookslane_app/features/orders/data/models/order_models.dart';
import 'package:bookslane_app/features/orders/domain/entities/order_record.dart';
import 'package:bookslane_app/features/orders/presentation/widgets/order_card.dart';
import 'package:bookslane_app/features/team/data/catalogue_activity_repository_impl.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/pages/activity_page.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';
import 'package:bookslane_app/features/team/presentation/widgets/sales_by_seller_card.dart';
import 'package:bookslane_app/features/team/presentation/widgets/seller_filter_bar.dart';
import 'package:bookslane_app/features/team/presentation/widgets/team_banner.dart';

import 'team_test_support.dart';

// ---- helpers ---------------------------------------------------------------

class _Tokens implements TokenStorage {
  @override
  Future<String?> readAccessToken() async => 'a';
  @override
  Future<String?> readRefreshToken() async => 'r';
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}
  @override
  Future<void> clear() async {}
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.body);
  final Map<String, dynamic> body;
  final requests = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_Adapter adapter) {
  final api = ApiClient(
    config: AppConfig.current.copyWith(enableLogging: false),
    storage: _Tokens(),
  );
  api.dio.httpClientAdapter = adapter;
  return api;
}

Map<String, dynamic> _summaryJson() => {
  'name': 'Ashim',
  'greeting': 'Good morning',
  'orders_today': 6,
  'copies_today': 6,
  'revenue_today': 1200,
  'total_products': 9,
  'scope': 'shop',
  'seller_id': null,
  'by_seller': [
    {
      'seller_id': '5',
      'name': 'Ashim',
      'role': 'publisher',
      'status': 'owner',
      'orders': 1,
      'copies': 1,
      'revenue': 200,
      'share': 16.7,
    },
    {
      'seller_id': '11',
      'name': 'Asha',
      'role': 'worker',
      'status': 'active',
      'orders': 3,
      'copies': 3,
      'revenue': 600,
      'share': 50,
    },
    {
      'seller_id': '12',
      'name': 'Bala',
      'role': 'worker',
      'status': 'removed',
      'orders': 2,
      'copies': 2,
      'revenue': 400,
      'share': 33.3,
    },
    {
      'seller_id': null,
      'name': 'Unknown',
      'role': null,
      'status': 'unknown',
      'orders': 0,
      'copies': 0,
      'revenue': 0,
      'share': 0,
    },
  ],
};

class _FakeDashboard implements DashboardRepository {
  _FakeDashboard(this.summary);
  final DashboardSummary summary;
  final asked = <String?>[];
  @override
  Future<DashboardSummary> fetchSummary({String? sellerId}) async {
    asked.add(sellerId);
    return summary;
  }
}

List<SellerSales> _rows() => [
  const SellerSales(
    sellerId: '5',
    name: 'Ashim',
    status: 'owner',
    orders: 1,
    copies: 1,
    revenue: 200,
    share: 17,
  ),
  const SellerSales(
    sellerId: '11',
    name: 'Asha',
    status: 'active',
    orders: 3,
    copies: 3,
    revenue: 600,
    share: 50,
  ),
  const SellerSales(
    sellerId: '12',
    name: 'Bala',
    status: 'removed',
    orders: 2,
    copies: 2,
    revenue: 400,
    share: 33,
  ),
  const SellerSales(
    sellerId: null,
    name: 'Unknown',
    status: 'unknown',
    orders: 0,
    copies: 0,
    revenue: 0,
    share: 0,
  ),
];

Widget _host(Widget child, {List<SingleChildWidget> providers = const []}) {
  final app = MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );
  return providers.isEmpty
      ? app
      : MultiProvider(providers: providers, child: app);
}

// ---- tests -----------------------------------------------------------------

void main() {
  group('the free-period banner', () {
    test('says when it ends in the last 14 days, and nothing otherwise', () {
      expect(
        teamBannerText(trialStatus(daysLeft: 14)),
        'Free team access ends in 14 days',
      );
      expect(
        teamBannerText(trialStatus(daysLeft: 3)),
        'Free team access ends in 3 days',
      );
      expect(
        teamBannerText(trialStatus(daysLeft: 1)),
        'Free team access ends tomorrow',
      );
      expect(
        teamBannerText(trialStatus(daysLeft: 0)),
        'Free team access ends today',
      );
      expect(teamBannerText(trialStatus(daysLeft: 15)), isNull);
      expect(teamBannerText(trialStatus(daysLeft: 41)), isNull);
      expect(teamBannerText(null), isNull, reason: 'feature off / unreadable');
    });

    test('is silent once subscribed or ended, and never mentions money', () {
      final sub = TeamStatus(
        role: 'publisher',
        state: TeamState.subscribed,
        seatsTotal: 2,
        seatsUsed: 1,
        trialEndsAt: DateTime.utc(2027),
        daysLeft: 3,
        canAddMember: true,
      );
      final ended = TeamStatus(
        role: 'publisher',
        state: TeamState.ended,
        seatsTotal: 2,
        seatsUsed: 1,
        trialEndsAt: DateTime.utc(2027),
        daysLeft: 0,
        canAddMember: false,
      );
      expect(teamBannerText(sub), isNull);
      expect(teamBannerText(ended), isNull);
      final all = [0, 1, 7]
          .map((d) => teamBannerText(trialStatus(daysLeft: d))!)
          .join(' ')
          .toLowerCase();
      for (final w in ['subscribe', 'price', 'plan', 'pay', 'upgrade']) {
        expect(all.contains(w), isFalse, reason: w);
      }
    });

    testWidgets('shows for a team member too', (tester) async {
      final repo = FakeTeamRepository(
        status: trialStatus(daysLeft: 5, role: 'worker'),
      );
      final c = TeamBannerController(repo);
      await c.load();
      await tester.pumpWidget(
        _host(
          const TeamBanner(),
          providers: [
            ChangeNotifierProvider<TeamBannerController>.value(value: c),
          ],
        ),
      );
      expect(find.text('Free team access ends in 5 days'), findsOneWidget);
    });
  });

  group('the seller filter', () {
    test('learns the choices from the breakdown: Me first, removed kept, unknown left out', () {
      final c = SellerFilterController(
        _FakeDashboard(
          const DashboardSummary(
            name: '',
            greeting: '',
            ordersToday: 0,
            revenueToday: 0,
            totalProducts: 0,
          ),
        ),
        enabled: true,
      );
      expect(c.hasChoices, isFalse);
      c.updateFrom(_rows());
      expect(c.options.map((o) => o.id), ['me', '11', '12']);
      expect(c.options.map((o) => o.label), ['Me', 'Asha', 'Bala']);
      expect(c.options.last.note, 'removed');
      expect(c.hasChoices, isTrue);
    });

    test('a narrowed summary (no breakdown) keeps the last list', () {
      final c = SellerFilterController(
        _FakeDashboard(
          const DashboardSummary(
            name: '',
            greeting: '',
            ordersToday: 0,
            revenueToday: 0,
            totalProducts: 0,
          ),
        ),
        enabled: true,
      )..updateFrom(_rows());
      c.updateFrom(null);
      expect(c.options, hasLength(3));
    });

    test('a team member gets no filter at all', () {
      final c = SellerFilterController(
        _FakeDashboard(
          const DashboardSummary(
            name: '',
            greeting: '',
            ordersToday: 0,
            revenueToday: 0,
            totalProducts: 0,
          ),
        ),
        enabled: false,
      )..updateFrom(_rows());
      c.select('11');
      expect(c.hasChoices, isFalse);
      expect(c.selected, isNull);
    });

    testWidgets(
      'chips: All, Me, each member; removed is marked; tapping selects',
      (tester) async {
        final c = SellerFilterController(
          _FakeDashboard(
            const DashboardSummary(
              name: '',
              greeting: '',
              ordersToday: 0,
              revenueToday: 0,
              totalProducts: 0,
            ),
          ),
          enabled: true,
        )..updateFrom(_rows());
        await tester.pumpWidget(
          _host(
            const SellerFilterBar(),
            providers: [
              ChangeNotifierProvider<SellerFilterController>.value(value: c),
            ],
          ),
        );
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Me'), findsOneWidget);
        expect(find.text('Asha'), findsOneWidget);
        expect(find.text('Bala (removed)'), findsOneWidget);
        await tester.tap(find.text('Asha'));
        await tester.pump();
        expect(c.selected, '11');
        await tester.tap(find.text('All'));
        await tester.pump();
        expect(c.selected, isNull);
      },
    );

    testWidgets('draws nothing for a team member', (tester) async {
      final c = SellerFilterController(
        _FakeDashboard(
          const DashboardSummary(
            name: '',
            greeting: '',
            ordersToday: 0,
            revenueToday: 0,
            totalProducts: 0,
          ),
        ),
        enabled: false,
      );
      await tester.pumpWidget(
        _host(
          const SellerFilterBar(),
          providers: [
            ChangeNotifierProvider<SellerFilterController>.value(value: c),
          ],
        ),
      );
      expect(find.byKey(const Key('seller-filter')), findsNothing);
    });
  });

  group('the dashboard', () {
    test('parses the breakdown and the per-seller scope', () async {
      final adapter = _Adapter(_summaryJson());
      final s = await DashboardRepositoryImpl(apiClient: _api(adapter))
          .fetchSummary();
      expect(s.copiesToday, 6);
      expect(s.isSellerScope, isFalse);
      expect(s.bySeller, hasLength(4));
      expect(s.bySeller![1].name, 'Asha');
      expect(s.bySeller![2].isRemoved, isTrue);
      expect(s.bySeller![3].isUnknown, isTrue);
      expect(
        adapter.requests.single.queryParameters.containsKey('seller_id'),
        isFalse,
      );
    });

    test('asks for one seller with seller_id', () async {
      final adapter = _Adapter(
        {
          ..._summaryJson(),
          'scope': 'seller',
          'seller_id': '11',
          'by_seller': null,
        }..remove('by_seller'),
      );
      final s = await DashboardRepositoryImpl(apiClient: _api(adapter))
          .fetchSummary(sellerId: '11');
      expect(adapter.requests.single.queryParameters['seller_id'], '11');
      expect(s.isSellerScope, isTrue);
      expect(s.sellerId, '11');
      expect(s.bySeller, isNull);
    });

    testWidgets(
      'the breakdown lists everyone, marks removed, and the rows add up',
      (tester) async {
        await tester.pumpWidget(_host(SalesBySellerCard(rows: _rows())));
        expect(find.text('Me'), findsOneWidget);
        expect(find.text('Asha'), findsOneWidget);
        expect(find.text('Bala (removed)'), findsOneWidget);
        expect(find.text('Earlier orders (no seller)'), findsOneWidget);
        expect(_rows().fold<double>(0, (a, r) => a + r.revenue), 1200);
      },
    );
  });

  group('orders', () {
    Map<String, dynamic> orderJson({bool withSeller = true}) => {
      'id': '1',
      'order_number': 'BL-1',
      'status': 'placed',
      'subtotal': 100,
      'discount_amount': 0,
      'total': 100,
      'item_count': 1,
      'placed_at': '2026-09-01T10:00:00.000Z',
      if (withSeller) 'seller': {'id': '11', 'name': 'Asha', 'role': 'worker'},
      if (withSeller) 'placed_from': {'device_name': 'Pixel 7'},
      'items': [
        {
          'book_id': 'store-7',
          'source': 'store',
          'title': 'A Book',
          'unit_price': 100,
          'quantity': 1,
          'line_total': 100,
        },
      ],
    };

    test('the seller and device are read; an older server sends neither', () {
      final o = orderRecordFromJson(orderJson());
      expect(o.seller!.name, 'Asha');
      expect(o.seller!.isMember, isTrue);
      expect(o.placedFromDevice, 'Pixel 7');
      final old = orderRecordFromJson(orderJson(withSeller: false));
      expect(old.seller, isNull);
      expect(old.placedFromDevice, isNull);
    });

    test('the seller filter goes to the server and does not count as a panel filter', () {
      const f = OrderFilters(sellerId: '11');
      expect(f.toQuery()['seller_id'], '11');
      expect(OrderFilters.initial.toQuery().containsKey('seller_id'), isFalse);
      expect(f.copyWith(clearSellerId: true).sellerId, isNull);
    });

    testWidgets(
      'the card says who sold it, and on which phone for the publisher',
      (tester) async {
        await tester.pumpWidget(
          _host(
            OrderCard(order: orderRecordFromJson(orderJson()), onTap: () {}),
          ),
        );
        expect(find.text('Sold by Asha · Pixel 7'), findsOneWidget);
      },
    );

    testWidgets('a member sees no device (the server does not send it)', (
      tester,
    ) async {
      final json = orderJson()..remove('placed_from');
      await tester.pumpWidget(
        _host(OrderCard(order: orderRecordFromJson(json), onTap: () {})),
      );
      expect(find.text('Sold by Asha'), findsOneWidget);
    });
  });

  group('books', () {
    BookModel model(Map<String, dynamic> extra) => BookModel(
      id: 7,
      name: 'Gone',
      subtitle: 'x',
      sku: 's',
      author: 'a',
      description: '',
      language: 'en',
      category: '1',
      binding: 'paperback',
      price: 100,
      discount: 0,
      discountType: 'flat',
      effectivePrice: 100,
      quantity: 3,
      isActive: true,
      createdAt: DateTime.utc(2026),
      createdByName: extra['c'] as String?,
      updatedByName: extra['u'] as String?,
    );

    test('"Last edited by" wins, then "Added by", else nothing', () {
      expect(
        model({'c': 'Ashim', 'u': 'Asha'}).toEntity().editedByLine,
        'Last edited by Asha',
      );
      expect(model({'c': 'Ashim'}).toEntity().editedByLine, 'Added by Ashim');
      expect(model({}).toEntity().editedByLine, isNull);
    });

    testWidgets(
      'the card shows the line; the bin is only there when delete is allowed',
      (tester) async {
        final book = model({'c': 'Ashim', 'u': 'Asha'}).toEntity();
        await tester.pumpWidget(_host(BookCard(book: book, onEdit: () {})));
        expect(find.text('Last edited by Asha'), findsOneWidget);
        expect(
          find.byIcon(Icons.delete_outline_rounded),
          findsNothing,
          reason: 'a member cannot delete',
        );
        await tester.pumpWidget(
          _host(BookCard(book: book, onEdit: () {}, onDelete: () {})),
        );
        expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget);
      },
    );
  });

  group('activity', () {
    Map<String, dynamic> row({String outcome = 'applied'}) => {
      'id': '1',
      'source': 'store',
      'product_id': '7',
      'title': 'Gone Book',
      'action': 'updated',
      'changes': {
        'price': {'from': 250, 'to': 299},
        'cover': {'replaced': true},
      },
      'actor': {'id': '11', 'name': 'Asha', 'role': 'worker'},
      'device': {'id': 'd1', 'name': 'Pixel 7'},
      'outcome': outcome,
      'author': 'F. Scott',
      'created_at': '2026-09-01T10:00:07.000Z',
    };

    test('changes become readable lines', () {
      final c = parseCatalogueChange(row());
      expect(c.fields, ['Price: 250 → 299', 'Cover: replaced']);
      expect(c.actorName, 'Asha');
      expect(c.deviceName, 'Pixel 7');
    });

    test('a page of the history is read with its paging', () {
      final page = parseCatalogueChanges({
        'data': [row()],
        'pagination': {'page': 1, 'total_pages': 3},
      });
      expect(page.changes, hasLength(1));
      expect(page.hasMore, isTrue);
    });

    testWidgets(
      'the publisher sees who did what; a failed attempt stays visible',
      (tester) async {
        tester.view.physicalSize = const Size(900, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = _FakeActivity([
          parseCatalogueChange(row()),
          parseCatalogueChange({...row(), 'id': '2', 'outcome': 'failed'}),
        ]);
        final c = SellerFilterController(
          _FakeDashboard(
            const DashboardSummary(
              name: '',
              greeting: '',
              ordersToday: 0,
              revenueToday: 0,
              totalProducts: 0,
            ),
          ),
          enabled: true,
        )..updateFrom(_rows());
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<CatalogueActivityRepository>.value(value: repo),
              ChangeNotifierProvider<SellerFilterController>.value(value: c),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ActivityPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // A table: Activity, By, Status, Date.
        expect(find.byKey(const Key('activity-table')), findsOneWidget);
        final header = find.byKey(const Key('activity-header'));
        for (final column in const ['Activity', 'By', 'Status', 'Date']) {
          expect(
            find.descendant(of: header, matching: find.text(column)),
            findsOneWidget,
            reason: column,
          );
        }
        expect(find.text('Book edited'), findsNWidgets(2));
        expect(find.text('Gone Book'), findsNWidgets(2));
        expect(find.text('Asha'), findsNWidgets(2));
        // The book's author stays; the field lines and the shelf are gone.
        expect(find.text('F. Scott'), findsNWidgets(2));
        expect(find.text('Price: 250 → 299'), findsNothing);
        expect(find.text('My Store'), findsNothing);
        final title = tester.widget<Text>(find.text('Gone Book').first);
        expect(title.style!.color, Colors.black);
        expect(find.text('Done'), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        // 10:00:07 UTC is 3:30:07 pm in the shop's time, seconds included.
        expect(find.text('1 Sep 2026'), findsNWidgets(2));
        expect(find.text('3:30:07 pm'), findsNWidgets(2));
        // The dropdown sits in the top-right of the bar.
        final filter = find.byKey(const Key('activity-filter'));
        expect(tester.getTopRight(filter).dx, greaterThan(700));
        expect(tester.getTopRight(filter).dy, lessThan(80));
        // Filtering by one person asks the server for that person.
        await tester.tap(filter);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Asha').last);
        await tester.pumpAndSettle();
        expect(repo.asked.last, '11');
      },
    );

    testWidgets(
      'the newest change is on top, and the page has the app margins',
      (tester) async {
        tester.view.physicalSize = const Size(900, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = _FakeActivity([
          parseCatalogueChange({
            ...row(),
            'id': 'old',
            'created_at': '2026-08-01T10:00:00.000Z',
          }),
          parseCatalogueChange({
            ...row(),
            'id': 'new',
            'action': 'quantity',
            'created_at': '2026-09-05T10:00:00.000Z',
          }),
        ]);
        final c = SellerFilterController(
          _FakeDashboard(
            const DashboardSummary(
              name: '',
              greeting: '',
              ordersToday: 0,
              revenueToday: 0,
              totalProducts: 0,
            ),
          ),
          enabled: true,
        )..updateFrom(_rows());
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<CatalogueActivityRepository>.value(value: repo),
              ChangeNotifierProvider<SellerFilterController>.value(value: c),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ActivityPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.byKey(const Key('change-new'))).dy,
          lessThan(tester.getTopLeft(find.byKey(const Key('change-old'))).dy),
        );
        expect(find.text('Quantity edited'), findsOneWidget);
        // Same side margins as the Books screen.
        expect(
          tester.getTopLeft(find.byKey(const Key('activity-table'))).dx,
          AppSpacing.page,
        );
      },
    );

    testWidgets('a phone-width screen fits long names without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _FakeActivity([
        parseCatalogueChange({
          ...row(),
          'title': 'The Extraordinarily Long Title of a Very Old Book',
          'actor': {'id': '11', 'name': 'Bhaskaracharya', 'role': 'worker'},
          'outcome': 'pending',
        }),
      ]);
      final c = SellerFilterController(
        _FakeDashboard(
          const DashboardSummary(
            name: '',
            greeting: '',
            ordersToday: 0,
            revenueToday: 0,
            totalProducts: 0,
          ),
        ),
        enabled: true,
      )..updateFrom(_rows());
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<CatalogueActivityRepository>.value(value: repo),
            ChangeNotifierProvider<SellerFilterController>.value(value: c),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ActivityPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Pending'), findsOneWidget);
    });

    testWidgets('an empty history says so', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<CatalogueActivityRepository>.value(
              value: _FakeActivity(const []),
            ),
            ChangeNotifierProvider<SellerFilterController>.value(
              value: SellerFilterController(
                _FakeDashboard(
                  const DashboardSummary(
                    name: '',
                    greeting: '',
                    ordersToday: 0,
                    revenueToday: 0,
                    totalProducts: 0,
                  ),
                ),
                enabled: true,
              ),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ActivityPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activity-empty')), findsOneWidget);
    });
  });
}

class _FakeActivity implements CatalogueActivityRepository {
  _FakeActivity(this.rows);
  final List<CatalogueChange> rows;
  final asked = <String?>[];
  @override
  Future<CatalogueChangePage> fetch({
    int page = 1,
    String? actorId,
    String? source,
  }) async {
    asked.add(actorId);
    return CatalogueChangePage(changes: rows, page: 1, pageCount: 1);
  }
}
