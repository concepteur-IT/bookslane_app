import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/auth/presentation/is_team_member.dart';
import 'package:bookslane_app/features/books/domain/entities/book.dart';
import 'package:bookslane_app/features/books/presentation/pages/delete_requests_page.dart';
import 'package:bookslane_app/features/books/presentation/providers/delete_requests_provider.dart';
import 'package:bookslane_app/features/team/presentation/pages/activity_page.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';

/// The Books tab's first screen: pick a shelf.
///
/// Two large targets rather than a segmented control — this is the whole
/// content of the tab, and both destinations are equally important.
class BooksHubPage extends StatelessWidget {
  const BooksHubPage({super.key, required this.onSourceSelected});

  final ValueChanged<BookSource> onSourceSelected;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.xl,
      ),
      children: [
        Text('Books', style: AppTypography.displayMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Choose which shelf you want to work on.',
          style: AppTypography.bodyMedium,
        ),

        const SizedBox(height: AppSpacing.xl),

        _SourceButton(
          source: BookSource.store,
          icon: Icons.storefront_outlined,
          onPressed: () => onSourceSelected(BookSource.store),
        ),

        const SizedBox(height: AppSpacing.md),

        _SourceButton(
          source: BookSource.publishings,
          icon: Icons.auto_stories_outlined,
          onPressed: () => onSourceSelected(BookSource.publishings),
        ),

        // Publisher only: books a team member asked to delete, waiting for a
        // decision.
        if (!isTeamMember(context)) ...[
          const SizedBox(height: AppSpacing.lg),
          const _DeleteRequestsButton(),
        ],

        // Publisher only: who added or edited what. A team member sees
        // "Last edited by" on each book instead.
        if (!isTeamMember(context)) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            key: const Key('open-activity'),
            icon: const Icon(Icons.history_rounded),
            label: const Text('Activity — who edited books'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                // The Activity page reuses the dashboard's list of team
                // members for its filter.
                builder: (_) =>
                    ChangeNotifierProvider<SellerFilterController>.value(
                      value: context.read<SellerFilterController>(),
                      child: const ActivityPage(),
                    ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "Delete requests (2)": books a team member asked to delete. The count is the
/// dashboard's shared one, so it is right on arrival and after each decision.
class _DeleteRequestsButton extends StatelessWidget {
  const _DeleteRequestsButton();

  @override
  Widget build(BuildContext context) {
    final badge = _maybeBadge(context);
    final count = badge?.count ?? 0;
    return OutlinedButton.icon(
      key: const Key('open-delete-requests'),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.delete_sweep_outlined),
      ),
      label: Text(
        count > 0
            ? 'Delete requests — $count waiting'
            : 'Delete requests from your team',
      ),
      onPressed: () => openDeleteRequests(context),
    );
  }

  static DeleteRequestsBadge? _maybeBadge(BuildContext context) {
    try {
      return context.watch<DeleteRequestsBadge>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}

/// One of the two large buttons.
class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.source,
    required this.icon,
    required this.onPressed,
  });

  final BookSource source;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.xlAll,
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            gradient: AppGradients.brandHeader,
            borderRadius: AppRadius.xlAll,
            boxShadow: AppShadows.card,
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: AppSizes.tileLg,
                height: AppSizes.tileLg,
                decoration: BoxDecoration(
                  color: AppColors.inverseText.withValues(alpha: 0.15),
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(
                  icon,
                  size: AppSizes.iconLg,
                  color: AppColors.inverseText,
                ),
              ),

              const SizedBox(width: AppSpacing.md),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.label,
                      style: AppTypography.headlineMedium.copyWith(
                        color: AppColors.brandHeaderText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      source.description,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.brandHeaderSubtitleText,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconLg,
                color: AppColors.brandHeaderText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
