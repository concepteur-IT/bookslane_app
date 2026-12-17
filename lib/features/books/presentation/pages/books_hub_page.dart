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
          const SizedBox(height: AppSpacing.md),
          const _DeleteRequestsButton(),
        ],

        // Publisher only: who added or edited what. A team member sees
        // "Last edited by" on each book instead.
        if (!isTeamMember(context)) ...[
          const SizedBox(height: AppSpacing.md),
          _HubCard(
            key: const Key('open-activity'),
            icon: const Icon(
              Icons.history_rounded,
              size: AppSizes.iconLg,
              color: AppColors.inverseText,
            ),
            title: 'Team Activities',
            subtitle: 'Changes made on book information',
            red: true,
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
    return _HubCard(
      key: const Key('open-delete-requests'),
      icon: Badge(
        isLabelVisible: count > 0,
        // White on the red card, so the count stays readable.
        backgroundColor: Colors.white,
        textColor: AppPalette.red500,
        label: Text('$count'),
        child: const Icon(
          Icons.delete_sweep_outlined,
          size: AppSizes.iconLg,
          color: AppColors.inverseText,
        ),
      ),
      title: count > 0 ? 'Delete Requests — $count waiting' : 'Delete Requests',
      subtitle: 'Book delete requests',
      red: true,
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

/// One of the two shelf cards.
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
    return _HubCard(
      icon: Icon(icon, size: AppSizes.iconLg, color: AppColors.inverseText),
      title: source.label,
      subtitle: source.description,
      onPressed: onPressed,
    );
  }
}

/// The card the hub is made of: icon tile, title, one line of subtext and an
/// arrow. My Store and My Publishings are purple; Delete Requests and Team
/// Activities use the same card in red with white text.
class _HubCard extends StatelessWidget {
  const _HubCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPressed,
    this.red = false,
  });

  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;

  /// Red background with white text, for the publisher's team actions.
  final bool red;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: AppRadius.xlAll,
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            color: red ? AppPalette.red500 : null,
            gradient: red ? null : AppGradients.brandHeader,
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
                child: Center(child: icon),
              ),

              const SizedBox(width: AppSpacing.md),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.headlineMedium.copyWith(
                        color: red ? Colors.white : AppColors.brandHeaderText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      subtitle,
                      style: AppTypography.bodyMedium.copyWith(
                        color: red
                            ? Colors.white
                            : AppColors.brandHeaderSubtitleText,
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
