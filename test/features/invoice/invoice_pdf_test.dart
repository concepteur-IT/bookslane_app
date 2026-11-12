import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:bookslane_app/features/invoice/data/invoice_pdf.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';

Future<InvoiceFonts> _fonts() async {
  Future<pw.Font> f(String p) async =>
      pw.Font.ttf(ByteData.sublistView(await File(p).readAsBytes()));
  return InvoiceFonts(
    regular: await f('assets/fonts/Roboto-Regular.ttf'),
    bold: await f('assets/fonts/Roboto-Bold.ttf'),
  );
}

InvoiceData _data({bool discount = false, Uint8List? logo}) => InvoiceData(
  orderNumber: 'BL-20261106-7K2QXM',
  invoiceNumber: 'IN-9620',
  date: DateTime(2026, 11, 6, 13, 52, 16),
  seller: const InvoiceParty(
    name: 'Suprokash',
    address: '16, Radhanath Mullick Lane, College Street, Kolkata : 700012',
  ),
  customer: const InvoiceParty(name: 'Samay publication', mobile: '9433138802'),
  lines: const [
    InvoiceLine(
      title: 'Sesh Mrito Pakhi',
      publisher: 'Suprokash',
      mrp: 520,
      price: 364,
      quantity: 3,
    ),
  ],
  subtotal: 1092,
  discount: discount ? 92 : 0,
  total: discount ? 1000 : 1092,
  logo: logo,
);

void main() {
  test('InvoiceLine works out the discount and total', () {
    const l = InvoiceLine(
      title: 't',
      publisher: 'p',
      mrp: 520,
      price: 364,
      quantity: 3,
    );
    expect(l.discountPercent, 30);
    expect(l.total, 1092);
    expect(
      const InvoiceLine(
        title: 't',
        publisher: '',
        mrp: 100,
        price: 100,
        quantity: 1,
      ).discountPercent,
      0,
    );
  });

  test('A4 and thermal PDFs build, with and without logo/discount', () async {
    final fonts = await _fonts();
    final logo = File(Platform.environment['LOGO'] ?? 'none').existsSync()
        ? await File(Platform.environment['LOGO']!).readAsBytes()
        : null;
    final out = Platform.environment['OUT_DIR'];

    for (final withDiscount in [false, true]) {
      final d = _data(discount: withDiscount, logo: logo);
      final a4 = await InvoicePdf.a4(d, fonts);
      final th = await InvoicePdf.thermal(d, fonts);
      for (final b in [a4, th]) {
        expect(String.fromCharCodes(b.take(5)), '%PDF-');
      }
      if (out != null) {
        await File('$out/a4_${withDiscount ? 'disc' : 'plain'}.pdf')
            .writeAsBytes(a4);
        await File('$out/thermal_${withDiscount ? 'disc' : 'plain'}.pdf')
            .writeAsBytes(th);
      }
    }
  });

  test('thermal PDF builds at both Bluetooth printable widths', () async {
    final fonts = await _fonts();
    final out = Platform.environment['OUT_DIR'];
    for (final mm in [72.0, 48.0]) {
      final bytes = await InvoicePdf.thermal(
        _data(discount: true),
        fonts,
        printableMm: mm,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      if (out != null) await File('$out/bt_$mm.pdf').writeAsBytes(bytes);
    }
  });

  test('an unreadable logo never breaks the invoice', () async {
    final bytes = await InvoicePdf.a4(
      _data(logo: Uint8List.fromList([1, 2, 3])),
      await _fonts(),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
