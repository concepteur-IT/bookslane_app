import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';

/// The red "+ Add" pill.
class AddPillButton extends StatelessWidget {
  const AddPillButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ctaBackground,
      borderRadius: AppRadius.pillAll,
      child: InkWell(
        borderRadius: AppRadius.pillAll,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: AppSizes.iconMd,
                color: AppColors.ctaIcon,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                'Add',
                style: AppTypography.titleMedium.copyWith(
                  color: AppColors.ctaText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
