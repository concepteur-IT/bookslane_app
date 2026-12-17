import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/orders/presentation/order_format.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';
import 'package:bookslane_app/features/team/presentation/providers/activity_provider.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';

/// Team Activities: who changed what on the books, as a table — Activity, By,
/// Status, Date — newest first. The publisher's view of the book history;
/// members never see this, they see "Last edited by" on a book.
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
    // The API filters by account id; "me" is not one, so the publisher's own
    // edits are found under "All".
    final choices = [
      for (final p in people)
        if (p.id != 'me') p,
    ];

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: InnerPageAppBar(
        title: 'Team Activities',
        subtitle: 'Changes made on book information',
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          if (choices.isNotEmpty)
            _PersonFilter(
              choices: choices,
              selected: provider.actorId,
              onChanged: (id) => provider.load(actorId: id),
            ),
        ],
      ),
      body: _Body(provider: provider),
    );
  }
}

/// The top-right dropdown: All, or one team member.
class _PersonFilter extends StatelessWidget {
  const _PersonFilter({
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  final List<SellerOption> choices;
  final String? selected;
  final ValueChanged<String?> onChanged;

  static String _label(SellerOption o) =>
      o.note == null ? o.label : '${o.label} (${o.note})';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        border: Border.all(color: AppColors.borderColor),
        borderRadius: AppRadius.mdAll,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          key: const Key('activity-filter'),
          value: selected,
          isExpanded: true,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          style: AppTypography.bodyMedium,
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('All')),
            for (final o in choices)
              DropdownMenuItem<String?>(
                value: o.id,
                child: Text(_label(o), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.provider});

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

    // Latest first, whatever order the pages arrived in.
    final changes = [...provider.changes]..sort((a, b) => b.at.compareTo(a.at));

    return RefreshIndicator(
      onRefresh: () => provider.load(keep: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // The same page margins as the Books screen.
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.lg,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        children: [
          _ActivityTable(changes: changes),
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

/// Column widths, shared by the header and every row.
const int _activityFlex = 6;
const int _byFlex = 3;
const int _statusFlex = 3;
const int _dateFlex = 3;

class _ActivityTable extends StatelessWidget {
  const _ActivityTable({required this.changes});

  final List<CatalogueChange> changes;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('activity-table'),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _HeaderRow(),
          for (final c in changes) _ChangeRow(change: c),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.buttonSmall.copyWith(
      color: AppColors.inverseText,
      fontSize: 14,
      letterSpacing: 0.3,
    );
    return Container(
      key: const Key('activity-header'),
      color: AppColors.ctaBackground,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            flex: _activityFlex,
            child: Text('Activity', style: style),
          ),
          Expanded(
            flex: _byFlex,
            child: Text('By', style: style),
          ),
          Expanded(
            flex: _statusFlex,
            child: Text('Status', style: style),
          ),
          Expanded(
            flex: _dateFlex,
            child: Text('Date', style: style),
          ),
        ],
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({required this.change});

  final CatalogueChange change;

  /// What was done, in a few words: "Quantity edited", "Delete requested".
  static String activity(CatalogueChange c) => switch (c.action) {
    'created' => 'Book added',
    'updated' => 'Book edited',
    'quantity' => 'Quantity edited',
    'deleted' => 'Book deleted',
    'delete_requested' => 'Delete requested',
    'delete_cancelled' => 'Delete cancelled',
    _ => c.action,
  };

  @override
  Widget build(BuildContext context) {
    final c = change;
    final by = c.actorName.isEmpty ? 'Someone' : c.actorName;
    final at = toIst(c.at);
    return Container(
      key: Key('change-${c.id}'),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.dividerColor)),
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: _activityFlex,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity(c),
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.title,
                    style: AppTypography.bodySmall.copyWith(
                      color: Colors.black,
                    ),
                  ),
                  if (c.author != null)
                    Text(c.author!, style: AppTypography.caption),
                ],
              ),
            ),
          ),
          Expanded(
            flex: _byFlex,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Text(by, style: AppTypography.bodySmall),
            ),
          ),
          Expanded(
            flex: _statusFlex,
            child: Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: Align(
                alignment: Alignment.topLeft,
                child: _StatusTag(change: c),
              ),
            ),
          ),
          Expanded(
            flex: _dateFlex,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDay(at),
                  key: Key('change-date-${c.id}'),
                  style: AppTypography.bodySmall,
                ),
                Text(
                  istClock(c.at),
                  key: Key('change-time-${c.id}'),
                  style: AppTypography.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Done", "Pending" or "Failed". A failed attempt stays visible.
class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.change});

  final CatalogueChange change;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = change.isFailed
        ? ('Failed', AppColors.errorText, AppColors.errorBackground)
        : change.isPending
        ? ('Pending', AppColors.warningText, AppColors.warningBackground)
        : ('Done', AppColors.successText, AppColors.successBackground);
    return Container(
      key: Key('change-status-${change.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll),
      child: Text(label, style: AppTypography.caption.copyWith(color: fg)),
    );
  }
}
