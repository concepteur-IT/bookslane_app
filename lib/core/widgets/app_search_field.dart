import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';

/// Opens a barcode scanner and resolves to the code read, or null when the
/// user backs out. Injected so this widget stays free of the camera package
/// (and so a test can answer without one).
typedef BarcodeScanner = Future<String?> Function(BuildContext context);

/// Search box used at the top of list screens.
///
/// Sits on the grey page canvas, so it overrides the theme's grey input fill
/// with the card surface to stay legible.
///
/// Give it a [scanner] and it gets a scan icon: tapping it opens the camera,
/// and the code read is typed into the box and searched straight away — the
/// same as if the person had typed it. A clear (×) button appears beside it
/// while the box has text, to get back to the full list.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.hintText = 'Search stores, orders, products...',
    this.dense = false,
    this.scanner,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String hintText;

  /// Trims the field to [AppSizes.minTapTarget] tall, so it lines up with
  /// square icon buttons on the same row.
  final bool dense;

  /// Shows the scan icon when set.
  final BarcodeScanner? scanner;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  TextEditingController? _own;

  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final scan = widget.scanner;
    if (scan == null) return;
    final code = await scan(context);
    if (code == null || code.isEmpty || !mounted) return;
    _set(code);
  }

  /// Types [text] into the box and runs the search for it.
  void _set(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.onChanged?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final scanner = widget.scanner;
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      textInputAction: TextInputAction.search,
      style: AppTypography.input,
      cursorColor: AppColors.inputCursor,
      decoration: InputDecoration(
        hintText: widget.hintText,
        contentPadding: widget.dense
            ? const EdgeInsets.symmetric(
                vertical: AppSpacing.sm + 2,
                horizontal: AppSpacing.xxs,
              )
            : null,
        fillColor: AppColors.surfaceBackground,
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.sm),
          child: Icon(Icons.search_rounded, size: AppSizes.iconLg),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: scanner == null
            ? null
            : ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (value.text.isNotEmpty)
                      IconButton(
                        key: const Key('search-clear'),
                        tooltip: 'Clear',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => _set(''),
                      ),
                    IconButton(
                      key: const Key('search-scan'),
                      tooltip: 'Scan ISBN',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: _scan,
                    ),
                  ],
                ),
              ),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      ),
    );
  }
}
