import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/books/presentation/pages/delete_requests_page.dart';
import 'package:bookslane_app/features/books/presentation/providers/delete_requests_provider.dart';

/// "2 delete requests are waiting for you" — on every tab of the owner's
/// dashboard, until they are decided. Tapping opens the requests.
class DeleteRequestsBanner extends StatelessWidget {
  const DeleteRequestsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<DeleteRequestsBadge>().count;
    if (count <= 0) return const SizedBox.shrink();

    return Material(
      color: AppColors.brandSoftBackground,
      child: InkWell(
        key: const Key('delete-requests-banner'),
        onTap: () => openDeleteRequests(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.delete_outline_rounded,
                size: AppSizes.iconSm,
                color: AppColors.brandPrimary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  count == 1
                      ? '1 delete request is waiting for you'
                      : '$count delete requests are waiting for you',
                  style: AppTypography.bodySmall,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: AppSizes.iconSm),
            ],
          ),
        ),
      ),
    );
  }
}
