import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';
import 'package:bookslane_app/features/books/presentation/providers/delete_requests_provider.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';

/// Opens the owner's delete requests. Whatever the owner decides, the shared
/// [badge] is refreshed on the way back.
Future<void> openDeleteRequests(BuildContext context) async {
  final repository = context.read<DeleteRequestsRepository>();
  final badge = maybeDeleteRequestsBadge(context);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<DeleteRequestsProvider>(
        create: (_) => DeleteRequestsProvider(repository, badge: badge)..load(),
        child: const DeleteRequestsPage(),
      ),
    ),
  );
  badge?.load();
}

/// The shared count, or null on a screen shown without one (a test, a preview).
DeleteRequestsBadge? maybeDeleteRequestsBadge(BuildContext context) {
  try {
    return context.read<DeleteRequestsBadge>();
  } on ProviderNotFoundException {
    return null;
  }
}

/// A team member asked for these books to be deleted. The books are hidden
/// until the owner decides: **Confirm** deletes one for good, **Cancel** brings
/// it back.
class DeleteRequestsPage extends StatelessWidget {
  const DeleteRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DeleteRequestsProvider>();
    final waiting = provider.waiting;
    final decided = provider.decided;

    Widget body;
    if (!provider.hasLoaded) {
      body = provider.error != null
          ? _Problem(message: provider.error!, onRetry: provider.load)
          : const Center(child: CircularProgressIndicator());
    } else if (waiting.isEmpty && decided.isEmpty) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'No delete requests. When a team member deletes a book, it '
            'comes here for you to confirm or cancel.',
            key: Key('requests-empty'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: provider.load,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (provider.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  provider.error!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.errorText,
                  ),
                ),
              ),
            if (waiting.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Text(
                  'Nothing is waiting for you.',
                  key: const Key('requests-none-waiting'),
                  style: AppTypography.bodyMedium,
                ),
              )
            else ...[
              Text(
                'Waiting for you (${waiting.length})',
                key: const Key('requests-waiting-heading'),
                style: AppTypography.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'These books are hidden until you decide. Confirm to delete '
                'one for good, or cancel to bring it back.',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            // One table: the ones waiting first, then the decided ones.
            _RequestsTable(requests: [...waiting, ...decided]),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: InnerPageAppBar(
        title: 'Delete requests',
        subtitle: waiting.isEmpty ? null : '${waiting.length} waiting',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: body,
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              key: const Key('requests-retry'),
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The requests as a table: Book (title and author), Member, Status.
class _RequestsTable extends StatelessWidget {
  const _RequestsTable({required this.requests});

  final List<DeleteRequest> requests;

  static const int bookFlex = 5;
  static const int memberFlex = 3;
  static const int statusFlex = 3;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('requests-table'),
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
          for (final r in requests) _RequestRow(request: r),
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
    );
    return Container(
      key: const Key('requests-header'),
      color: AppColors.ctaBackground,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            flex: _RequestsTable.bookFlex,
            child: Text('Book', style: style),
          ),
          Expanded(
            flex: _RequestsTable.memberFlex,
            child: Text('Member', style: style),
          ),
          Expanded(
            flex: _RequestsTable.statusFlex,
            child: Text('Status', style: style),
          ),
        ],
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request});

  final DeleteRequest request;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<DeleteRequestsProvider>();
    final busy = context.select<DeleteRequestsProvider, bool>(
      (p) => p.busyId != null,
    );
    final r = request;
    final who = r.requestedByName.isEmpty ? 'A team member' : r.requestedByName;
    final author = r.author;
    return Container(
      key: Key('request-${r.id}'),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.dividerColor)),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: _RequestsTable.bookFlex,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.title,
                        style: AppTypography.titleMedium.copyWith(
                          color: Colors.black,
                        ),
                      ),
                      if (author != null && author.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(author, style: AppTypography.bodySmall),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: _RequestsTable.memberFlex,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(who, style: AppTypography.bodyMedium),
                      // Exactly when they asked.
                      Text(
                        '${istDay(r.requestedAt)}\n${istClock(r.requestedAt)}',
                        key: Key('request-asked-${r.id}'),
                        style: AppTypography.caption,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: _RequestsTable.statusFlex,
                child: _StatusCell(request: r),
              ),
            ],
          ),
          if (r.isPending) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: Key('request-cancel-${r.id}'),
                    onPressed: busy ? null : () => _cancel(context, provider),
                    child: const Text('CANCEL — KEEP THE BOOK'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: FilledButton(
                    key: Key('request-approve-${r.id}'),
                    onPressed: busy ? null : () => _approve(context, provider),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ctaBackground,
                    ),
                    child: const Text('CONFIRM DELETE'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _approve(
    BuildContext context,
    DeleteRequestsProvider provider,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete this book?'),
        content: Text(
          '"${request.title}" and its cover image will be deleted for good. '
          'Orders that include it are kept, and will show that the book has '
          'been deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Not yet'),
          ),
          TextButton(
            key: const Key('confirm-approve'),
            onPressed: () => Navigator.of(d).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ctaBackground,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final failure = await provider.approve(request);
    if (!context.mounted) return;
    failure == null
        ? AppToast.success(context, '"${request.title}" deleted.')
        : AppToast.error(context, failure);
  }

  Future<void> _cancel(
    BuildContext context,
    DeleteRequestsProvider provider,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Keep this book?'),
        content: Text(
          '"${request.title}" will be brought back, with its price, stock '
          'and cover, and can be sold again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Not yet'),
          ),
          TextButton(
            key: const Key('confirm-cancel'),
            onPressed: () => Navigator.of(d).pop(true),
            child: const Text('Bring it back'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final failure = await provider.cancel(request);
    if (!context.mounted) return;
    failure == null
        ? AppToast.success(context, '"${request.title}" is back on the shelf.')
        : AppToast.error(context, failure);
  }
}

/// "Pending", "Approved" or "Cancelled", with who decided and when beneath it.
class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.request});

  final DeleteRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final (label, fg, bg) = switch (r.status) {
      DeleteRequestStatus.pending => (
        'Pending',
        AppColors.warningText,
        AppColors.warningBackground,
      ),
      DeleteRequestStatus.approved => (
        'Approved',
        AppColors.errorText,
        AppColors.errorBackground,
      ),
      DeleteRequestStatus.cancelled => (
        'Cancelled',
        AppColors.successText,
        AppColors.successBackground,
      ),
    };
    final name = r.decidedByName;
    final at = r.decidedAt;
    final by = r.isPending || name == null ? null : 'by $name';
    final when = r.isPending || at == null
        ? null
        : '${istDay(at)}\n${istClock(at)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          key: Key('request-outcome-${r.id}'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.xxs,
          ),
          decoration: BoxDecoration(color: bg, borderRadius: AppRadius.mdAll),
          child: Text(label, style: AppTypography.caption.copyWith(color: fg)),
        ),
        if (by != null) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(by, style: AppTypography.bodySmall),
        ],
        if (when != null)
          Text(
            when,
            key: Key('request-decided-${r.id}'),
            style: AppTypography.caption,
          ),
      ],
    );
  }
}
