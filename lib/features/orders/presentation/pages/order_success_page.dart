import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/presentation/invoice_sheet.dart';
import 'package:bookslane_app/features/orders/domain/entities/order.dart';

/// The thank-you screen after an order is placed. Continue goes back to the
/// signed-in shell, which is still on the Shop tab.
///
/// Right away it offers the invoice — Share (the phone's share sheet) or Print
/// (thermal printer) — in a popup, and keeps an Invoice button for reopening it.
class OrderSuccessPage extends StatefulWidget {
  const OrderSuccessPage({super.key, required this.order, this.invoice});

  final PlacedOrder order;

  /// What the invoice prints; null skips the invoice offer entirely.
  final InvoiceData? invoice;

  @override
  State<OrderSuccessPage> createState() => _OrderSuccessPageState();
}

class _OrderSuccessPageState extends State<OrderSuccessPage> {
  PlacedOrder get order => widget.order;

  @override
  void initState() {
    super.initState();
    if (widget.invoice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openInvoice());
    }
  }

  Future<void> _openInvoice() {
    if (!mounted) return Future.value();
    return showInvoiceSheet(
      context,
      draft: widget.invoice!,
      service: context.read<InvoiceService>(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // The order is done; back must not return to a checkout that no longer
      // has a cart.
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.screenBackground,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 88,
                  color: AppColors.successText,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Thank you!', style: AppTypography.headlineMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Your order has been placed.',
                  style: AppTypography.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Order ${order.orderNumber}',
                  style: AppTypography.titleMedium,
                ),
                Text(
                  'Total ₹${order.total.toStringAsFixed(2)}',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.xl),
                if (widget.invoice != null) ...[
                  OutlinedButton.icon(
                    onPressed: _openInvoice,
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: const Text('SHARE / PRINT INVOICE'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                CtaButton(
                  label: 'Continue shopping',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
