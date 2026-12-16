import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/orders/presentation/order_format.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';
import 'package:bookslane_app/features/team/presentation/providers/activity_provider.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';

/// Who added or edited which book, from which phone — the publisher's view of
/// the book history. Members never see this; they see "Last edited by" on a
/// book.
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ActivityProvider>(
      create: (_) =>
          ActivityProvider(context.read<CatalogueActivityRepository>())..load(),
      child: const _ActivityView(),
    );
  }
}

class _ActivityView extends StatelessWidget {
  const _ActivityView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityProvider>();
    final people = context.watch<SellerFilterController>().options;

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: InnerPageAppBar(
        title: 'Activity',
        subtitle: 'Who added or edited books',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Column(
        children: [
          if (people.length > 1)
            SizedBox(
              height: 44,
              child: ListView(
                key: const Key('activity-filter'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                children: [
                  _chip(provider, 'Everyone', null, null),
                  for (final p in people)
                    // The API filters by account id; "me" is not one, so the
                    // publisher's own edits are found under "Everyone".
                    if (p.id != 'me') _chip(provider, p.label, p.id, p.note),
                ],
              ),
            ),
          Expanded(child: _List(provider: provider)),
        ],
      ),
    );
  }

  Widget _chip(
    ActivityProvider provider,
    String label,
    String? id,
    String? note,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Center(
        child: ChoiceChipButton(
          label: note == null ? label : '$label ($note)',
          isSelected: provider.actorId == id,
          onPressed: () => provider.load(actorId: id),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({required this.provider});

  final ActivityProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.changes.isEmpty) {
      if (provider.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (provider.error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(provider.error!, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: () => provider.load(keep: true),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        );
      }
      return Center(
        child: Text(
          'No book changes yet.',
          key: const Key('activity-empty'),
          style: AppTypography.bodyMedium,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.load(keep: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final change in provider.changes) ...[
            _ChangeCard(change: change),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (provider.hasMore)
            Center(
              child: TextButton(
                onPressed: provider.isLoading ? null : provider.loadMore,
                child: Text(provider.isLoading ? 'Loading…' : 'Load more'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.change});

  final CatalogueChange change;

  static String _verb(CatalogueChange c) => switch (c.action) {
    'created' => 'added',
    'updated' => 'edited',
    'quantity' => 'changed the stock of',
    'deleted' => 'deleted',
    'delete_requested' => 'asked to delete',
    'delete_cancelled' => 'cancelled the delete of',
    _ => c.action,
  };

  @override
  Widget build(BuildContext context) {
    final who = change.actorName.isEmpty ? 'Someone' : change.actorName;
    final role = change.actorRole == 'worker' ? '' : ' (you)';
    return Container(
      key: Key('change-${change.id}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$who$role ${_verb(change)} “${change.title}”',
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (change.isFailed)
                const StatusPill(
                  label: 'Failed',
                  color: AppColors.ctaBackground,
                )
              else if (change.isPending)
                const StatusPill(
                  label: 'Pending',
                  color: AppColors.secondaryText,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            [
              change.isStore ? 'My Store' : 'My Publishings',
              formatDayTime(toIst(change.at)),
              if (change.deviceName != null) change.deviceName!,
            ].join(' · '),
            style: AppTypography.caption,
          ),
          if (change.fields.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            for (final line in change.fields)
              Text(line, style: AppTypography.bodySmall),
          ],
        ],
      ),
    );
  }
}
