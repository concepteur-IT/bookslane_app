import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/printer.dart';

/// Lets the user pick the thermal printer (from those the phone is already
/// paired with) and its paper width. Returns null if dismissed.
Future<PrinterSettings?> showPrinterPicker(
  BuildContext context, {
  required InvoiceService service,
  PrinterSettings? current,
}) {
  return showModalBottomSheet<PrinterSettings>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.sheetBackground,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
    builder: (_) => _PrinterPicker(service: service, current: current),
  );
}

class _PrinterPicker extends StatefulWidget {
  const _PrinterPicker({required this.service, this.current});

  final InvoiceService service;
  final PrinterSettings? current;

  @override
  State<_PrinterPicker> createState() => _PrinterPickerState();
}

class _PrinterPickerState extends State<_PrinterPicker> {
  List<PrinterDevice>? _devices;
  String? _error;
  late int _paperMm = widget.current?.paperMm ?? 80;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _devices = null;
      _error = null;
    });
    try {
      final devices = await widget.service.pairedPrinters();
      if (mounted) setState(() => _devices = devices);
    } on PrinterFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not list Bluetooth devices.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devices;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Choose your printer',
                textAlign: TextAlign.center,
                style: AppTypography.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Paper width', style: AppTypography.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  for (final mm in const [58, 80]) ...[
                    ChoiceChip(
                      label: Text('$mm mm'),
                      selected: _paperMm == mm,
                      onSelected: (_) => setState(() => _paperMm = mm),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Paired Bluetooth devices',
                style: AppTypography.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Flexible(child: _list(devices)),
              TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(List<PrinterDevice>? devices) {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(_error!, style: AppTypography.bodyMedium),
      );
    }
    if (devices == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (devices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Text(
          'No paired devices. Switch the printer on, pair it in your phone’s '
          'Bluetooth settings, then tap Refresh.',
          style: AppTypography.bodyMedium,
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      children: [
        for (final d in devices)
          ListTile(
            leading: const Icon(Icons.print_rounded),
            title: Text(d.name.isEmpty ? d.address : d.name),
            subtitle: Text(d.address, style: AppTypography.caption),
            trailing: widget.current?.device == d
                ? const Icon(Icons.check_rounded, color: AppColors.successText)
                : null,
            onTap: () =>
                Navigator.of(context)
                    .pop(PrinterSettings(device: d, paperMm: _paperMm)),
          ),
      ],
    );
  }
}
