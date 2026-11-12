import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';
import 'package:bookslane_app/features/invoice/presentation/printer_picker.dart';

/// The popup shown once an order is placed: Share the invoice PDF, or Print it
/// on the thermal printer.
///
/// Shows straight away; the seller details and logo load in the background and
/// the two buttons switch on when they are ready (a second or so).
Future<void> showInvoiceSheet(
  BuildContext context, {
  required InvoiceData draft,
  required InvoiceService service,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.sheetBackground,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
    builder: (_) => _InvoiceSheet(draft: draft, service: service),
  );
}

class _InvoiceSheet extends StatefulWidget {
  const _InvoiceSheet({required this.draft, required this.service});

  final InvoiceData draft;
  final InvoiceService service;

  @override
  State<_InvoiceSheet> createState() => _InvoiceSheetState();
}

class _InvoiceSheetState extends State<_InvoiceSheet> {
  InvoiceData? _invoice;
  bool _sharing = false;
  bool _printing = false;
  PrinterSettings? _printer;
  final _shareKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.service.prepare(widget.draft).then((value) {
      if (mounted) setState(() => _invoice = value);
    });
    widget.service.savedPrinter().then((value) {
      if (mounted) setState(() => _printer = value);
    });
  }

  Rect? _shareOrigin() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _run(
    Future<void> Function(InvoiceData invoice) action,
    void Function(bool busy) setBusy,
    String failure,
  ) async {
    final invoice = _invoice;
    if (invoice == null) return;
    setState(() => setBusy(true));
    try {
      await action(invoice);
    } on PrinterFailure catch (problem) {
      if (mounted) AppToast.error(context, problem.message);
    } catch (_) {
      if (mounted) AppToast.error(context, failure);
    } finally {
      if (mounted) setState(() => setBusy(false));
    }
  }

  void _preview() {
    final invoice = _invoice;
    if (invoice == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _InvoicePreviewPage(
          title: 'Invoice ${invoice.invoiceNumber}',
          pdf: widget.service.previewPdf(invoice),
        ),
      ),
    );
  }

  /// Picks a printer when none is remembered (or [change] is asked for),
  /// then prints over Bluetooth.
  Future<void> _print({bool change = false}) async {
    var printer = _printer;
    if (printer == null || change) {
      final chosen = await showPrinterPicker(
        context,
        service: widget.service,
        current: printer,
      );
      if (chosen == null || !mounted) return;
      await widget.service.savePrinter(chosen);
      setState(() => _printer = printer = chosen);
    }

    final target = printer!;
    await _run(
      (i) async {
        await widget.service.printBluetooth(i, target);
        if (mounted) {
          AppToast.success(context, 'Sent to ${target.device.name}.');
        }
      },
      (b) => _printing = b,
      'Could not print the invoice.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _invoice != null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Invoice ${widget.draft.invoiceNumber}',
              textAlign: TextAlign.center,
              style: AppTypography.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Order ${widget.draft.orderNumber} · ₹${widget.draft.total.toStringAsFixed(2)}',
              textAlign: TextAlign.center,
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.md),
            TextButton.icon(
              onPressed: ready ? _preview : null,
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Preview invoice'),
            ),
            const SizedBox(height: AppSpacing.xs),
            KeyedSubtree(
              key: _shareKey,
              child: CtaButton(
                label: 'SHARE',
                icon: Icons.ios_share_rounded,
                isLoading: _sharing || !ready,
                onPressed: () => _run(
                  (i) => widget.service.share(i, origin: _shareOrigin()),
                  (b) => _sharing = b,
                  'Could not open the share sheet.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: (!ready || _printing) ? null : _print,
              icon: _printing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_rounded),
              label: const Text('PRINT'),
            ),
            if (_printer != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Text(
                  '${_printer!.device.name} · ${_printer!.paperMm} mm',
                  textAlign: TextAlign.center,
                  style: AppTypography.caption,
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextButton(
                  onPressed: (!ready || _printing)
                      ? null
                      : () => _print(change: true),
                  child: const Text('Change printer'),
                ),
                TextButton(
                  onPressed: (!ready || _printing)
                      ? null
                      : () => _run(
                          widget.service.printSystem,
                          (b) => _printing = b,
                          'Could not print the invoice.',
                        ),
                  child: const Text('Other printer…'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen look at the A4 invoice exactly as it will be shared.
class _InvoicePreviewPage extends StatelessWidget {
  const _InvoicePreviewPage({required this.title, required this.pdf});

  final String title;
  final Future<Uint8List> pdf;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfPreview(
        build: (_) => pdf,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowPrinting: false,
        allowSharing: false,
        useActions: false,
        pdfFileName: '$title.pdf',
      ),
    );
  }
}
