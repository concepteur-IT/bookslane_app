import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';
import 'package:bookslane_app/features/orders/data/models/order_models.dart';
import 'package:bookslane_app/features/orders/domain/entities/order_record.dart';
import 'package:bookslane_app/features/orders/presentation/order_invoice.dart';
import 'package:bookslane_app/features/orders/presentation/widgets/order_card.dart';
import 'package:bookslane_app/features/orders/presentation/widgets/order_details_dialog.dart';

class _Invoices implements InvoiceService {
  @override
  Future<InvoiceData> prepare(InvoiceData draft) async => draft;
  @override
  Future<PrinterSettings?> savedPrinter() async => null;
  @override
  Future<Uint8List> previewPdf(InvoiceData invoice) async => Uint8List(0);
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

final _order = OrderRecord(
  id: '42',
  orderNumber: 'BL-0042',
  status: 'placed',
  subtotal: 500,
  discountAmount: 50,
  total: 450,
  itemCount: 2,
  placedAt: DateTime(2026, 12, 20, 15, 30),
  customer: const OrderCustomer(name: 'Ravi', mobile: '9000000000'),
  items: const [
    OrderLine(
      bookId: 'store-1',
      title: 'Gitanjali',
      unitPrice: 250,
      quantity: 2,
      lineTotal: 500,
      mrp: 300,
      publisher: 'Visva-Bharati',
    ),
  ],
);

Widget _app(Widget body) => Provider<InvoiceService>.value(
  value: _Invoices(),
  child: MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: body),
  ),
);

void main() {
  test('a reprint carries the order\'s own numbers, buyer and lines', () {
    final invoice = invoiceForOrder(_order);
    expect(invoice.orderNumber, 'BL-0042');
    expect(invoice.invoiceNumber, 'IN-42');
    expect(invoice.date, _order.placedAt);
    expect(invoice.customer.name, 'Ravi');
    expect(invoice.lines.single.quantity, 2);
    expect(invoice.lines.single.price, 250);
    expect(invoice.lines.single.mrp, 300);
    expect(invoice.lines.single.publisher, 'Visva-Bharati');
    expect(invoice.discount, 50);
    expect(invoice.total, 450);
  });

  test('an older order line prints the paid price as its MRP', () {
    final line = orderRecordFromJson({
      'id': '1',
      'items': [
        {'title': 'Old', 'unit_price': 90, 'quantity': 1, 'mrp': null},
      ],
    });
    final printed = invoiceForOrder(line).lines.single;
    expect(printed.mrp, 90);
    expect(printed.publisher, '');
  });

  testWidgets('the button on an order card opens share/print, not details', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: OrderCard(order: _order, onTap: () => opened++),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('order-invoice-42')));
    await tester.pumpAndSettle();
    expect(opened, 0);
    expect(find.text('Invoice IN-42'), findsOneWidget);
    expect(find.text('SHARE'), findsOneWidget);
    expect(find.text('PRINT'), findsOneWidget);
  });

  testWidgets('order details offers it too', (tester) async {
    await tester.pumpWidget(_app(OrderDetailsDialog(order: _order)));
    await tester.tap(find.byKey(const Key('details-invoice')));
    await tester.pumpAndSettle();
    expect(find.text('Invoice IN-42'), findsOneWidget);
  });
}
