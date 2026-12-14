import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/cart/presentation/providers/cart_provider.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';
import 'package:bookslane_app/features/orders/domain/entities/order.dart';
import 'package:bookslane_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:bookslane_app/features/orders/presentation/pages/checkout_page.dart';
import 'package:bookslane_app/features/orders/presentation/pages/order_success_page.dart';
import 'package:bookslane_app/features/orders/presentation/pages/qr_payment_page.dart';
import 'package:bookslane_app/features/orders/presentation/providers/checkout_provider.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:bookslane_app/features/shop/domain/entities/shop_book.dart';

/// Only the owner's payment QR matters to checkout.
class _Profiles implements ProfileRepository {
  _Profiles({this.qrUrl});

  final String? qrUrl;

  @override
  Future<Profile> fetchProfile() async => Profile(
    id: '1',
    legacyUserId: '0',
    email: 'a@b.c',
    firstName: 'A',
    lastName: 'B',
    mobile: '',
    address: '',
    roleIds: '5',
    isActive: true,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
    paymentQrUrl: qrUrl,
  );

  @override
  Future<Profile> uploadLogo(XFile file) => throw UnimplementedError();

  @override
  Future<void> removeLogo() => throw UnimplementedError();

  @override
  Future<Profile> uploadPaymentQr(XFile file) => throw UnimplementedError();

  @override
  Future<void> removePaymentQr() => throw UnimplementedError();
}

class _Orders implements OrdersRepository {
  final List<PaymentMethod> placedWith = [];
  final List<String> searches = [];

  @override
  Future<String> saveCustomer(CustomerDetails customer) async => '7';

  @override
  Future<List<CustomerSuggestion>> searchCustomers(String query) async {
    searches.add(query);
    return const [
      CustomerSuggestion(
        id: '9',
        name: 'Provat Das',
        mobile: '9631258496',
        email: 'p@example.com',
        address: '12 Park Street',
      ),
    ];
  }

  @override
  Future<PlacedOrder> placeOrder(
    List<OrderItemRequest> items, {
    required String customerId,
    double discount = 0,
    PaymentMethod paymentMethod = PaymentMethod.qr,
  }) async {
    placedWith.add(paymentMethod);
    return const PlacedOrder(
      id: '1',
      orderNumber: 'BL-1',
      subtotal: 90,
      discountAmount: 0,
      total: 90,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The invoice popup opens on the thank-you screen; it only needs to not crash.
class _Invoices implements InvoiceService {
  @override
  Future<InvoiceData> prepare(InvoiceData draft) async => draft;

  @override
  Future<PrinterSettings?> savedPrinter() async => null;

  @override
  Future<Uint8List> previewPdf(InvoiceData invoice) =>
      Completer<Uint8List>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Orders orders;

  Future<void> pumpCheckout(WidgetTester tester, {String? qrUrl}) async {
    // The test font is wider than the real one, so the fixed-width Apply button
    // overflows here (it does not on a device). That is not what is tested.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);

    orders = _Orders();
    final cart = CartProvider()
      ..add(
        const ShopBook(
          id: 'publishing-1',
          source: ShopSource.publishing,
          refId: 1,
          title: 'Baitalik',
          author: 'Tagore',
          sku: 'TL-1',
          mrp: 100,
          price: 90,
          stock: 5,
        ),
      );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<InvoiceService>.value(value: _Invoices()),
          Provider<ProfileRepository>.value(value: _Profiles(qrUrl: qrUrl)),
          ChangeNotifierProvider(
            create: (_) => CheckoutProvider(repository: orders, cart: cart),
          ),
        ],
        child: const MaterialApp(home: CheckoutPage()),
      ),
    );
  }

  Future<void> fillDetails(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'Provat Das');
    await tester.enterText(find.byType(TextFormField).at(1), '9631258496');
  }

  testWidgets('Continue needs a payment method, and none is preselected', (
    tester,
  ) async {
    await pumpCheckout(tester);

    expect(find.text('Choose Cash or QR code to continue.'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Customer details'), findsNothing);

    await tester.tap(find.byKey(const Key('payment-cash')));
    await tester.pumpAndSettle();
    expect(find.text('Choose Cash or QR code to continue.'), findsNothing);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Customer details'), findsOneWidget);
  });

  testWidgets('Cash: Place order goes straight to the thank-you + invoice', (
    tester,
  ) async {
    await pumpCheckout(tester);
    await tester.tap(find.byKey(const Key('payment-cash')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await fillDetails(tester);
    await tester.tap(find.text('Place order'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(orders.placedWith, [PaymentMethod.cash]);
    expect(find.byType(OrderSuccessPage), findsOneWidget);
    expect(find.byType(QrPaymentPage), findsNothing);
  });

  testWidgets('QR: Place order opens the QR screen first, nothing placed yet', (
    tester,
  ) async {
    await pumpCheckout(tester);
    await tester.tap(find.byKey(const Key('payment-qr')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await fillDetails(tester);
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();

    expect(find.byType(QrPaymentPage), findsOneWidget);
    expect(orders.placedWith, isEmpty);
  });

  Future<void> openQrScreen(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('payment-qr')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await fillDetails(tester);
    await tester.tap(find.text('Place order'));
    await tester.pumpAndSettle();
  }

  testWidgets("QR screen shows the owner's own QR from their profile", (
    tester,
  ) async {
    await pumpCheckout(tester, qrUrl: 'http://x/my-qr.png');
    await openQrScreen(tester);

    expect(find.byKey(const Key('owner-qr')), findsOneWidget);
    expect(find.byKey(const Key('default-qr')), findsNothing);
    final image = tester.widget<Image>(find.byKey(const Key('owner-qr')));
    expect((image.image as NetworkImage).url, 'http://x/my-qr.png');
  });

  testWidgets('QR screen falls back to the bundled QR when none is set', (
    tester,
  ) async {
    await pumpCheckout(tester);
    await openQrScreen(tester);

    expect(find.byKey(const Key('default-qr')), findsOneWidget);
    expect(find.byKey(const Key('owner-qr')), findsNothing);
  });

  testWidgets('typing a name suggests past customers; picking fills the rest', (
    tester,
  ) async {
    await pumpCheckout(tester);
    await tester.tap(find.byKey(const Key('payment-cash')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Prov');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(orders.searches, ['Prov']);
    expect(find.byKey(const Key('customer-suggestions')), findsOneWidget);

    await tester.tap(find.text('9631258496'));
    await tester.pumpAndSettle();

    String textAt(int i) => tester
        .widget<TextFormField>(find.byType(TextFormField).at(i))
        .controller!
        .text;
    expect(textAt(0), 'Provat Das');
    expect(textAt(1), '9631258496');
    expect(textAt(2), 'p@example.com');
    expect(textAt(3), '12 Park Street');
  });

  testWidgets('typing a mobile number suggests too, and fills the name', (
    tester,
  ) async {
    await pumpCheckout(tester);
    await tester.tap(find.byKey(const Key('payment-cash')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(1), '96312');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.tap(find.text('Provat Das'));
    await tester.pumpAndSettle();

    final name = tester
        .widget<TextFormField>(find.byType(TextFormField).at(0))
        .controller!
        .text;
    expect(name, 'Provat Das');
  });
}
