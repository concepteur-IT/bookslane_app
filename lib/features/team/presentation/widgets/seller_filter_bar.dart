import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';

/// "Sold by: All · Me · Asha · Bala (removed)" — the publisher's member filter.
///
/// Draws nothing for a team member, or until there is someone besides the
/// publisher to choose.
class SellerFilterBar extends StatelessWidget {
  const SellerFilterBar({super.key});

  @override
  Widget build(BuildContext context) {
    final filter = context.watch<SellerFilterController>();
    if (!filter.hasChoices) return const SizedBox.shrink();

    return SizedBox(
      height: 44,
      child: ListView(
        key: const Key('seller-filter'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        children: [
          _chip(filter, 'All', null),
          for (final o in filter.options)
            _chip(
              filter,
              o.note == null ? o.label : '${o.label} (${o.note})',
              o.id,
            ),
        ],
      ),
    );
  }

  Widget _chip(SellerFilterController filter, String label, String? id) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Center(
        child: ChoiceChipButton(
          label: label,
          isSelected: filter.selected == id,
          onPressed: () => filter.select(id),
        ),
      ),
    );
  }
}
