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
              for (final r in waiting) _RequestCard(request: r),
            ],
            if (decided.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Decided',
                key: const Key('requests-decided-heading'),
                style: AppTypography.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final r in decided) _RequestCard(request: r),
            ],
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

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request});

  final DeleteRequest request;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<DeleteRequestsProvider>();
    final busy = context.select<DeleteRequestsProvider, bool>(
      (p) => p.busyId != null,
    );
    final r = request;
    final who = r.requestedByName.isEmpty ? 'A team member' : r.requestedByName;
    final copies = r.quantity == 1
        ? '1 copy left'
        : '${r.quantity} copies left';
    final details = [
      if (r.author != null) r.author!,
      if (r.isbn != null) 'ISBN ${r.isbn}',
      copies,
    ].join(' · ');

    return Container(
      key: Key('request-${r.id}'),
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$who wants to delete "${r.title}"',
            style: AppTypography.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(details, style: AppTypography.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Asked ${istSince(r.requestedAt)}'
            '${r.requestedDeviceName == null ? '' : ' on ${r.requestedDeviceName}'}',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (r.isPending)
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
            )
          else
            Text(
              r.status == DeleteRequestStatus.approved
                  ? 'Deleted${_by(r)}'
                  : 'Cancelled${_by(r)} — the book is back',
              key: Key('request-outcome-${r.id}'),
              style: AppTypography.bodyMedium.copyWith(
                color: r.status == DeleteRequestStatus.approved
                    ? AppColors.errorText
                    : AppColors.successText,
              ),
            ),
        ],
      ),
    );
  }

  static String _by(DeleteRequest r) {
    final name = r.decidedByName;
    final at = r.decidedAt;
    return '${name == null ? '' : ' by $name'}'
        '${at == null ? '' : ' on ${istDay(at)}'}';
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
