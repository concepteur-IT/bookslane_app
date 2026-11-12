import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'package:bookslane_app/features/invoice/data/bluetooth_printer.dart';
import 'package:bookslane_app/features/invoice/data/escpos_raster.dart';
import 'package:bookslane_app/features/invoice/data/invoice_pdf.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';

/// What the invoice screen needs from the outside world, so it can be tested
/// without a printer, a share sheet or a network.
abstract interface class InvoiceService {
  /// Fills in the seller (the signed-in publisher) and their logo. Never
  /// throws: with no profile or logo the invoice simply has less on it.
  Future<InvoiceData> prepare(InvoiceData draft);

  /// Opens the phone's share sheet with the A4 PDF (WhatsApp, email…).
  /// [origin] anchors the sheet on iPad.
  Future<void> share(InvoiceData invoice, {Rect? origin});

  /// The A4 invoice PDF, as shared — for the on-screen preview.
  Future<Uint8List> previewPdf(InvoiceData invoice);

  /// Sends the thermal-roll version to any printer the phone's own print
  /// dialog knows (AirPrint, vendor print services). A fallback for printers
  /// that are not paired over Bluetooth.
  Future<void> printSystem(InvoiceData invoice);

  /// Bluetooth printers the phone is paired with. Throws [PrinterFailure]
  /// (Bluetooth off, …).
  Future<List<PrinterDevice>> pairedPrinters();

  /// The printer used last time, or null if none was ever chosen.
  Future<PrinterSettings?> savedPrinter();
  Future<void> savePrinter(PrinterSettings settings);

  /// Draws the roll invoice at the printer's width and prints it over
  /// Bluetooth. Throws [PrinterFailure].
  Future<void> printBluetooth(InvoiceData invoice, PrinterSettings printer);
}

class DeviceInvoiceService implements InvoiceService {
  DeviceInvoiceService({
    required this.profiles,
    Dio? http,
    BluetoothPrinter bluetooth = const PluginBluetoothPrinter(),
  }) : _http = http ?? Dio(),
       // ignore: prefer_initializing_formals
       _bluetooth = bluetooth;

  final ProfileRepository profiles;
  final Dio _http;
  final BluetoothPrinter _bluetooth;

  static const _kName = 'printer.name';
  static const _kAddress = 'printer.address';
  static const _kPaper = 'printer.paperMm';

  InvoiceFonts? _fonts;

  Future<InvoiceFonts> _loadFonts() async {
    final cached = _fonts;
    if (cached != null) return cached;

    Future<pw.Font> asset(String path) async =>
        pw.Font.ttf(await rootBundle.load(path));

    // Bengali titles: a one-off download by `printing`; offline just means
    // those glyphs are blank, never a failed invoice.
    final fallback = <pw.Font>[];
    try {
      fallback.add(await PdfGoogleFonts.notoSansBengaliRegular());
    } catch (_) {}

    return _fonts = InvoiceFonts(
      regular: await asset('assets/fonts/Roboto-Regular.ttf'),
      bold: await asset('assets/fonts/Roboto-Bold.ttf'),
      fallback: fallback,
    );
  }

  @override
  Future<InvoiceData> prepare(InvoiceData draft) async {
    Profile? profile;
    try {
      profile = await profiles.fetchProfile();
    } catch (_) {}

    Uint8List? logo;
    final url = profile?.logoUrl;
    if (url != null) {
      try {
        final res = await _http.get<List<int>>(
          url,
          options: Options(
            responseType: ResponseType.bytes,
            receiveTimeout: const Duration(seconds: 10),
          ),
        );
        final data = res.data;
        if (data != null && data.isNotEmpty) logo = Uint8List.fromList(data);
      } catch (_) {}
    }

    final seller = profile == null
        ? draft.seller
        : InvoiceParty(
            name: profile.fullName.isEmpty ? profile.email : profile.fullName,
            address: profile.address,
            mobile: profile.mobile,
            email: profile.email,
          );
    return draft.withSeller(seller, logo);
  }

  @override
  Future<Uint8List> previewPdf(InvoiceData invoice) async =>
      InvoicePdf.a4(invoice, await _loadFonts());

  @override
  Future<void> share(InvoiceData invoice, {Rect? origin}) async {
    final bytes = await InvoicePdf.a4(invoice, await _loadFonts());
    final name = 'Invoice-${invoice.invoiceNumber}.pdf';
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
        subject: 'Invoice ${invoice.invoiceNumber}',
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Future<void> printSystem(InvoiceData invoice) async {
    final bytes = await InvoicePdf.thermal(invoice, await _loadFonts());
    await Printing.layoutPdf(
      name: 'Invoice-${invoice.invoiceNumber}',
      format: PdfPageFormat.roll80,
      onLayout: (_) async => bytes,
    );
  }

  @override
  Future<List<PrinterDevice>> pairedPrinters() => _bluetooth.pairedPrinters();

  @override
  Future<PrinterSettings?> savedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_kName);
    final address = prefs.getString(_kAddress);
    if (name == null || address == null) return null;
    return PrinterSettings(
      device: PrinterDevice(name: name, address: address),
      paperMm: prefs.getInt(_kPaper) ?? 80,
    );
  }

  @override
  Future<void> savePrinter(PrinterSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kName, settings.device.name);
    await prefs.setString(_kAddress, settings.device.address);
    await prefs.setInt(_kPaper, settings.paperMm);
  }

  @override
  Future<void> printBluetooth(
    InvoiceData invoice,
    PrinterSettings printer,
  ) async {
    // PDF → picture at the printer's own 203 dpi → ESC/POS raster.
    final pdf = await InvoicePdf.thermal(
      invoice,
      await _loadFonts(),
      printableMm: printer.printableMm,
    );
    final page = await Printing.raster(pdf, pages: [0], dpi: 203).first;
    final picture = img.decodePng(await page.toPng());
    if (picture == null) {
      throw const PrinterFailure('Could not prepare the invoice for printing.');
    }
    await _bluetooth.send(printer.device, escPosRaster(picture));
  }
}
