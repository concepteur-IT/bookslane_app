import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';
import 'package:bookslane_app/features/invoice/presentation/invoice_sheet.dart';

const _tm = PrinterDevice(name: 'TM-P80', address: 'AA:BB');

class _Service implements InvoiceService {
  final calls = <String>[];
  PrinterSettings? saved;
  PrinterFailure? printFailure;
  List<PrinterDevice> paired = const [_tm];

  @override
  Future<InvoiceData> prepare(InvoiceData draft) async =>
      draft.withSeller(const InvoiceParty(name: 'Suprokash'), null);

  @override
  Future<Uint8List> previewPdf(InvoiceData invoice) async => Uint8List(0);

  @override
  Future<void> share(InvoiceData invoice, {Rect? origin}) async =>
      calls.add('share:${invoice.seller.name}');

  @override
  Future<void> printSystem(InvoiceData invoice) async =>
      calls.add('system:${invoice.invoiceNumber}');

  @override
  Future<List<PrinterDevice>> pairedPrinters() async => paired;

  @override
  Future<PrinterSettings?> savedPrinter() async => saved;

  @override
  Future<void> savePrinter(PrinterSettings settings) async {
    saved = settings;
    calls.add('save:${settings.device.name}:${settings.paperMm}');
  }

  @override
  Future<void> printBluetooth(
    InvoiceData invoice,
    PrinterSettings printer,
  ) async {
    if (printFailure != null) throw printFailure!;
    calls.add('bt:${printer.device.name}:${invoice.seller.name}');
  }
}

Future<_Service> _open(WidgetTester tester, _Service service) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showInvoiceSheet(
              context,
              draft: InvoiceData(
                orderNumber: 'BL-1',
                invoiceNumber: 'IN-9',
                date: DateTime(2026),
                seller: const InvoiceParty(name: ''),
                customer: const InvoiceParty(name: 'Samay'),
                lines: const [],
                subtotal: 100,
                discount: 0,
                total: 100,
              ),
              service: service,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return service;
}

void main() {
  testWidgets('Share uses the prepared seller', (tester) async {
    final service = await _open(tester, _Service());
    expect(find.text('Invoice IN-9'), findsOneWidget);
    await tester.tap(find.text('SHARE'));
    await tester.pumpAndSettle();
    expect(service.calls, ['share:Suprokash']);
  });

  testWidgets('first Print asks for a printer + paper, remembers it, prints', (
    tester,
  ) async {
    final service = await _open(tester, _Service());

    await tester.tap(find.text('PRINT'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your printer'), findsOneWidget);

    await tester.tap(find.text('58 mm'));
    await tester.pump();
    await tester.tap(find.text('TM-P80'));
    await tester.pumpAndSettle();

    expect(service.calls, ['save:TM-P80:58', 'bt:TM-P80:Suprokash']);
    expect(find.text('TM-P80 · 58 mm'), findsOneWidget);
    expect(find.text('Sent to TM-P80.'), findsOneWidget);
  });

  testWidgets('a remembered printer prints straight away', (tester) async {
    final service = _Service()
      ..saved = const PrinterSettings(device: _tm, paperMm: 80);
    await _open(tester, service);

    await tester.tap(find.text('PRINT'));
    await tester.pumpAndSettle();

    expect(find.text('Choose your printer'), findsNothing);
    expect(service.calls, ['bt:TM-P80:Suprokash']);
  });

  testWidgets('a printer problem shows its message', (tester) async {
    final service = _Service()
      ..saved = const PrinterSettings(device: _tm)
      ..printFailure = const PrinterFailure('Bluetooth is off.');
    await _open(tester, service);

    await tester.tap(find.text('PRINT'));
    await tester.pumpAndSettle();

    expect(find.text('Bluetooth is off.'), findsOneWidget);
    expect(find.text('PRINT'), findsOneWidget); // still usable
  });

  testWidgets('with no paired devices the picker explains how to pair', (
    tester,
  ) async {
    final service = _Service()..paired = const [];
    await _open(tester, service);
    await tester.tap(find.text('PRINT'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No paired devices'), findsOneWidget);
  });

  testWidgets('"Other printer…" uses the system print dialog', (tester) async {
    final service = await _open(tester, _Service());
    await tester.tap(find.text('Other printer…'));
    await tester.pumpAndSettle();
    expect(service.calls, ['system:IN-9']);
  });
}
