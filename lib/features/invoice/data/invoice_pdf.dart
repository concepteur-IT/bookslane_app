import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:bookslane_app/features/invoice/domain/invoice.dart';

/// Fonts for the PDF. The built-in PDF fonts have no ₹ glyph, so Roboto is
/// bundled; [fallback] (Bengali) is optional and covers titles Roboto cannot.
class InvoiceFonts {
  const InvoiceFonts({
    required this.regular,
    required this.bold,
    this.fallback = const [],
  });

  final pw.Font regular;
  final pw.Font bold;
  final List<pw.Font> fallback;
}

String _money(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

String _dateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} '
      '${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

/// Draws the invoice. Two layouts of the same [InvoiceData]:
///
/// * [a4] — the one that is shared (WhatsApp, email…): the sample's layout.
/// * [thermal] — an 80 mm till roll for the thermal printer: black on white,
///   one column, rows stacked instead of a seven-column table that would be
///   unreadable at that width.
abstract final class InvoicePdf {
  static pw.Document _doc(InvoiceFonts f, String title) => pw.Document(
    title: title,
    theme: pw.ThemeData.withFont(
      base: f.regular,
      bold: f.bold,
      fontFallback: f.fallback,
    ),
  );

  static pw.Widget? _logo(
    Uint8List? bytes, {
    required double w,
    required double h,
  }) {
    if (bytes == null) return null;
    try {
      return pw.Container(
        width: w,
        height: h,
        alignment: pw.Alignment.centerLeft,
        child: pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain),
      );
    } catch (_) {
      return null; // an unreadable logo must never stop the invoice
    }
  }

  // ---------------------------------------------------------------- A4 ----

  static Future<Uint8List> a4(InvoiceData d, InvoiceFonts fonts) async {
    const grey = PdfColor.fromInt(0xFF666666);
    const line = PdfColor.fromInt(0xFFDDDDDD);
    const band = PdfColor.fromInt(0xFFF3F3F3);

    final label = pw.TextStyle(
      fontWeight: pw.FontWeight.bold,
      color: grey,
      fontSize: 11,
    );
    final text = pw.TextStyle(color: grey, fontSize: 11);

    pw.Widget labelled(String l, String v) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '$l: ', style: label),
            pw.TextSpan(text: v, style: text),
          ],
        ),
      ),
    );

    pw.Widget cell(
      String t, {
      bool head = false,
      pw.Alignment? align,
      double pad = 5,
    }) => pw.Container(
      padding: pw.EdgeInsets.all(pad),
      alignment: align ?? pw.Alignment.centerLeft,
      child: pw.Text(
        t,
        style: pw.TextStyle(
          fontSize: head ? 9 : 10,
          color: grey,
          fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );

    final widths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(34),
      1: const pw.FlexColumnWidth(3),
      2: const pw.FlexColumnWidth(2),
      3: const pw.FixedColumnWidth(42),
      4: const pw.FixedColumnWidth(68),
      5: const pw.FixedColumnWidth(52),
      6: const pw.FixedColumnWidth(74),
      7: const pw.FixedColumnWidth(68),
    };

    final doc = _doc(fonts, 'Invoice ${d.invoiceNumber}');
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (_) => [
          if (_logo(d.logo, w: 190, h: 40) case final logo?) ...[
            logo,
            pw.SizedBox(height: 14),
          ],
          pw.Text(
            'Tax Invoice/Bill of Supply/Cash Memo',
            style: pw.TextStyle(fontSize: 14, color: grey),
          ),
          pw.SizedBox(height: 28),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Sold By:', style: label),
                    pw.Text(
                      [
                        d.seller.name,
                        if (d.seller.address.isNotEmpty) d.seller.address,
                      ].join('\n'),
                      style: text,
                    ),
                    pw.SizedBox(height: 14),
                    pw.Text('Billing Address:', style: label),
                    pw.Text(
                      [
                        d.customer.name,
                        if (d.customer.address.isNotEmpty) d.customer.address,
                        if (d.customer.mobile.isNotEmpty)
                          'Mobile : ${d.customer.mobile}',
                      ].join('\n'),
                      style: text,
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 24),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    labelled('Order No', d.orderNumber),
                    labelled('Order Date', _dateTime(d.date)),
                    labelled('Invoice No', d.invoiceNumber),
                    labelled('Invoice Date', _dateTime(d.date)),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 26),
          pw.Table(
            border: pw.TableBorder.all(color: line),
            columnWidths: widths,
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: band),
                children: [
                  for (final h in const [
                    'SL No.',
                    'Name',
                    'Publisher',
                    'MRP',
                    'Discount(%)',
                    'Quantity',
                    'Discount price(₹)',
                    'Total Price(₹)',
                  ])
                    cell(h, head: true),
                ],
              ),
              for (final (i, l) in d.lines.indexed)
                pw.TableRow(
                  children: [
                    cell('${i + 1}'),
                    cell(l.title),
                    cell(l.publisher),
                    cell(_money(l.mrp)),
                    cell('${l.discountPercent}%'),
                    cell('${l.quantity}'),
                    cell(_money(l.price)),
                    cell(_money(l.total)),
                  ],
                ),
            ],
          ),
          // Totals: a two-cell table lined up under the Total Price column.
          pw.Table(
            border: pw.TableBorder(
              left: const pw.BorderSide(color: line),
              right: const pw.BorderSide(color: line),
              bottom: const pw.BorderSide(color: line),
              verticalInside: const pw.BorderSide(color: line),
              horizontalInside: const pw.BorderSide(color: line),
            ),
            columnWidths: const {
              0: pw.FlexColumnWidth(),
              1: pw.FixedColumnWidth(68),
            },
            children: [
              if (d.hasDiscount) ...[
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: band),
                  children: [
                    cell('Subtotal', align: pw.Alignment.center, head: true),
                    cell('₹ ${_money(d.subtotal)}', head: true),
                  ],
                ),
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: band),
                  children: [
                    cell('Discount', align: pw.Alignment.center, head: true),
                    cell('- ₹ ${_money(d.discount)}', head: true),
                  ],
                ),
              ],
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: band),
                children: [
                  cell('Total Amount', align: pw.Alignment.center, head: true),
                  cell('₹ ${_money(d.total)}', head: true),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 34),
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text(
                  'For ${d.seller.name}',
                  style: pw.TextStyle(fontSize: 10, color: grey),
                ),
                pw.Text(
                  'Authorized Signatory',
                  style: pw.TextStyle(fontSize: 10, color: grey),
                ),
                if (d.seller.address.isNotEmpty) ...[
                  pw.SizedBox(height: 12),
                  pw.Text(
                    d.seller.address,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 10, color: grey),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  // ------------------------------------------------------------ thermal ---

  /// [printableMm] null = the 80 mm roll for the system print dialog; a value
  /// (72 or 48) draws exactly the printable width of a Bluetooth printer, so
  /// the picture sent to it needs no scaling.
  static Future<Uint8List> thermal(
    InvoiceData d,
    InvoiceFonts fonts, {
    double? printableMm,
  }) async {
    final format = printableMm == null
        ? PdfPageFormat.roll80.copyWith(
            marginLeft: 6,
            marginRight: 6,
            marginTop: 8,
            marginBottom: 12,
          )
        : PdfPageFormat(
            printableMm * PdfPageFormat.mm,
            double.infinity,
            marginLeft: 2,
            marginRight: 2,
            marginTop: 4,
            marginBottom: 6,
          );
    final logoWidth = (format.availableWidth).clamp(0.0, 190.0);

    const ink = PdfColors.black;
    pw.TextStyle s(double size, {bool bold = false}) => pw.TextStyle(
      fontSize: size,
      color: ink,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );

    pw.Widget rule() => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Divider(height: 1, thickness: 0.6, color: ink),
    );

    pw.Widget row(String l, String r, {bool bold = false}) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(l, style: s(9, bold: bold)),
        pw.Text(r, style: s(9, bold: bold)),
      ],
    );

    final doc = _doc(fonts, 'Invoice ${d.invoiceNumber}');
    doc.addPage(
      pw.Page(
        pageFormat: format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (_logo(d.logo, w: logoWidth, h: 38) case final logo?) ...[
              pw.Center(child: logo),
              pw.SizedBox(height: 6),
            ],
            pw.Center(
              child: pw.Text(
                d.seller.name,
                style: s(11, bold: true),
                textAlign: pw.TextAlign.center,
              ),
            ),
            if (d.seller.address.isNotEmpty)
              pw.Center(
                child: pw.Text(
                  d.seller.address,
                  style: s(8),
                  textAlign: pw.TextAlign.center,
                ),
              ),
            pw.SizedBox(height: 4),
            pw.Center(
              child: pw.Text(
                'Tax Invoice/Bill of Supply/Cash Memo',
                style: s(8, bold: true),
              ),
            ),
            rule(),
            pw.Text('Order No: ${d.orderNumber}', style: s(8)),
            pw.Text('Invoice No: ${d.invoiceNumber}', style: s(8)),
            pw.Text('Date: ${_dateTime(d.date)}', style: s(8)),
            rule(),
            pw.Text('Billing Address:', style: s(8, bold: true)),
            pw.Text(d.customer.name, style: s(8)),
            if (d.customer.address.isNotEmpty)
              pw.Text(d.customer.address, style: s(8)),
            if (d.customer.mobile.isNotEmpty)
              pw.Text('Mobile : ${d.customer.mobile}', style: s(8)),
            rule(),
            for (final (i, l) in d.lines.indexed) ...[
              pw.Text('${i + 1}. ${l.title}', style: s(9, bold: true)),
              if (l.publisher.isNotEmpty) pw.Text(l.publisher, style: s(8)),
              pw.SizedBox(height: 1),
              row(
                '${l.quantity} x ${_money(l.price)}'
                '${l.discountPercent > 0 ? '  (MRP ${_money(l.mrp)}, ${l.discountPercent}% off)' : ''}',
                _money(l.total),
              ),
              pw.SizedBox(height: 4),
            ],
            rule(),
            if (d.hasDiscount) ...[
              row('Subtotal', '₹ ${_money(d.subtotal)}'),
              row('Discount', '- ₹ ${_money(d.discount)}'),
            ],
            row('Total Amount', '₹ ${_money(d.total)}', bold: true),
            rule(),
            pw.SizedBox(height: 6),
            pw.Center(child: pw.Text('For ${d.seller.name}', style: s(8))),
            pw.Center(child: pw.Text('Authorized Signatory', style: s(8))),
          ],
        ),
      ),
    );
    return doc.save();
  }
}
