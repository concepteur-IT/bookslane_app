import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:bookslane_app/features/orders/presentation/order_format.dart';

/// Today's sales split by who sold them. The rows add up to the shop total —
/// including members who were suspended or removed, and orders that carry no
/// seller — so the publisher can always reconcile the figures.
class SalesBySellerCard extends StatelessWidget {
  const SalesBySellerCard({super.key, required this.rows});

  final List<SellerSales> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('sales-by-seller'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sales by seller today', style: AppTypography.titleMedium),
          const Divider(height: AppSpacing.lg),
          for (final row in rows) _Row(row: row),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row});

  final SellerSales row;

  @override
  Widget build(BuildContext context) {
    final muted = row.isRemoved || row.status == 'suspended';
    final name = row.isOwner
        ? 'Me'
        : row.isUnknown
        ? 'Earlier orders (no seller)'
        : row.name;
    final tag = switch (row.status) {
      'removed' => ' (removed)',
      'suspended' => ' (suspended)',
      _ => '',
    };

    return Padding(
      key: Key('seller-row-${row.sellerId ?? 'none'}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs + 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$name$tag',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyMedium.copyWith(
                color: muted ? AppColors.secondaryText : AppColors.bodyText,
              ),
            ),
          ),
          Text(
            '${row.copies} ${row.copies == 1 ? 'book' : 'books'}',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 88,
            child: Text(
              formatMoney(row.revenue),
              textAlign: TextAlign.end,
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${row.share.round()}%',
              textAlign: TextAlign.end,
              style: AppTypography.caption,
            ),
          ),
        ],
      ),
    );
  }
}
