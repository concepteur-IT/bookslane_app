import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/pages/add_member_page.dart';
import 'package:bookslane_app/features/team/presentation/providers/team_provider.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';
import 'package:bookslane_app/features/team/presentation/team_messages.dart';
import 'package:bookslane_app/features/team/presentation/widgets/credentials_dialog.dart';

/// The publisher's team: who is on it, where they are signed in, and the
/// controls — add, **Log out**, suspend / re-activate, reset password, remove.
class TeamPage extends StatelessWidget {
  const TeamPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<TeamProvider>(
      create: (_) => TeamProvider(context.read<TeamRepository>())..load(),
      child: const _TeamView(),
    );
  }
}

class _TeamView extends StatelessWidget {
  const _TeamView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeamProvider>();
    final status = provider.status;

    return Scaffold(
      appBar: InnerPageAppBar(
        title: 'Team',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Builder(
        builder: (context) {
          if (status == null) {
            if (provider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            return _Problem(
              message: provider.error ?? 'Team members are not available yet.',
              onRetry: provider.load,
            );
          }
          return RefreshIndicator(
            onRefresh: provider.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _Header(status: status),
                const SizedBox(height: AppSpacing.md),
                _AddArea(status: status),
                const SizedBox(height: AppSpacing.md),
                if (provider.members.isEmpty)
                  _Empty(status: status)
                else
                  for (final member in provider.members) ...[
                    _MemberCard(member: member, ended: status.isEnded),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                // Removed members stay on record (their orders and book edits
                // still carry their name); the publisher can see who they were.
                if (provider.removedMembers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Removed (${provider.removedMembers.length})',
                    key: const Key('removed-heading'),
                    style: AppTypography.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Removed members cannot sign in. Tap RESTORE to bring '
                    'someone back.',
                    style: AppTypography.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final member in provider.removedMembers) ...[
                    _RemovedCard(
                      member: member,
                      canRestore: !status.isEnded && !status.isFull,
                      why: status.isEnded
                          ? 'The team period has ended.'
                          : status.isFull
                          ? 'No free seat. Suspend or remove someone first.'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.status});

  final TeamStatus status;

  @override
  Widget build(BuildContext context) {
    final ended = status.isEnded;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ended
            ? AppColors.surfaceBackground
            : AppColors.brandSoftBackground,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ended ? Icons.lock_clock_rounded : Icons.groups_rounded,
            color: ended ? AppColors.secondaryText : AppColors.brandPrimary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              teamHeadline(status),
              key: const Key('team-headline'),
              style: AppTypography.titleMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddArea extends StatelessWidget {
  const _AddArea({required this.status});

  final TeamStatus status;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeamProvider>();

    if (status.isEnded) {
      // One plain line; no price, no link, no subscribe button (R1.1).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            teamEndedHelp,
            key: const Key('team-ended-help'),
            style: AppTypography.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          const _AddButton(onPressed: null),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _AddButton(
          onPressed: provider.canAdd
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChangeNotifierProvider.value(
                      value: provider,
                      child: const AddMemberPage(),
                    ),
                  ),
                )
              : null,
        ),
        if (!status.canAddMember && status.isFull) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'All ${status.seatsTotal} seats are in use. Suspend or remove a '
            'member to add another.',
            key: const Key('team-full-note'),
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: IgnorePointer(
        ignoring: onPressed == null,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            enabled: onPressed != null,
            button: true,
            label: 'Add team member',
            child: AddPillButton(onPressed: onPressed ?? () {}),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.status});

  final TeamStatus status;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Column(
        children: [
          const Icon(
            Icons.group_add_outlined,
            size: AppSizes.logoTile,
            color: AppColors.disabledText,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            status.isEnded
                ? 'You have no team members.'
                : 'No team members yet. Add up to ${status.seatsTotal} people '
                      'who sell from your shop.',
            key: const Key('team-empty'),
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge,
          ),
        ],
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.member, required this.ended});

  final TeamMember member;
  final bool ended;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeamProvider>();
    final busy = provider.isBusy(member.id);
    final suspended = member.status == TeamMemberStatus.suspended;
    // After the period, members cannot sign in: show them greyed.
    final greyed = ended || suspended;
    final session = member.activeSession;

    final (pillLabel, pillColor) = suspended
        ? ('Suspended', AppColors.secondaryText)
        : ended
        ? ('Team access ended', AppColors.secondaryText)
        : ('Active', AppColors.successText);

    return Opacity(
      opacity: greyed ? 0.6 : 1,
      child: Container(
        key: Key('member-${member.id}'),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(member.label, style: AppTypography.titleMedium),
                      if (member.email != null)
                        Text(
                          member.email!,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                    ],
                  ),
                ),
                StatusPill(label: pillLabel, color: pillColor),
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(left: AppSpacing.xs),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                // Always in the tree (just disabled while busy), so its context
                // is still alive to show the result when the call finishes.
                _Menu(member: member, ended: ended, enabled: !busy),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (session != null) ...[
              Row(
                children: [
                  const Icon(
                    Icons.smartphone_rounded,
                    size: AppSizes.iconSm,
                    color: AppColors.secondaryText,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      signedInLine(session),
                      key: Key('signed-in-${member.id}'),
                      style: AppTypography.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              // Never hidden in a menu: it is the recovery for a lost phone or
              // a forgotten logout.
              OutlinedButton.icon(
                key: Key('logout-${member.id}'),
                onPressed: busy ? null : () => _confirmLogOut(context),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('LOG OUT'),
              ),
            ] else
              Text(
                'Not signed in',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogOut(BuildContext context) async {
    final provider = context.read<TeamProvider>();
    final device = member.activeSession?.deviceName ?? 'their phone';
    final yes = await _confirm(
      context,
      title: 'Log ${member.label} out of $device?',
      body:
          'They will be signed out right away and can sign in again on any '
          'phone.',
      action: 'LOG OUT',
    );
    if (yes != true || !context.mounted) return;
    final result = await provider.signOut(member);
    if (!context.mounted) return;
    _report(context, result);
  }
}

enum _MenuAction { suspend, activate, reset, remove }

class _Menu extends StatelessWidget {
  const _Menu({
    required this.member,
    required this.ended,
    required this.enabled,
  });

  final TeamMember member;
  final bool ended;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final suspended = member.status == TeamMemberStatus.suspended;
    return PopupMenuButton<_MenuAction>(
      key: Key('menu-${member.id}'),
      tooltip: 'More',
      enabled: enabled,
      onSelected: (action) => _run(context, action),
      itemBuilder: (_) => [
        if (suspended)
          // Re-activating needs a live period and a free seat.
          PopupMenuItem(
            value: _MenuAction.activate,
            enabled: !ended,
            child: const Text('Re-activate'),
          )
        else
          const PopupMenuItem(
            value: _MenuAction.suspend,
            child: Text('Suspend'),
          ),
        const PopupMenuItem(
          value: _MenuAction.reset,
          child: Text('Reset password'),
        ),
        const PopupMenuItem(value: _MenuAction.remove, child: Text('Remove')),
      ],
    );
  }

  Future<void> _run(BuildContext context, _MenuAction action) async {
    final provider = context.read<TeamProvider>();
    switch (action) {
      case _MenuAction.suspend:
        final yes = await _confirm(
          context,
          title: 'Suspend ${member.label}?',
          body:
              'They are signed out now and cannot sign in until you '
              're-activate them. Their seat is freed.',
          action: 'SUSPEND',
        );
        if (yes == true && context.mounted) {
          final result = await provider.suspend(member);
          if (!context.mounted) return;
          _report(context, result);
        }
      case _MenuAction.activate:
        final result = await provider.activate(member);
        if (!context.mounted) return;
        _report(context, result);
      case _MenuAction.remove:
        final yes = await _confirm(
          context,
          title: 'Remove ${member.label}?',
          body:
              'Their account is closed and the seat is freed. Their past '
              'orders and book changes stay in your records.',
          action: 'REMOVE',
        );
        if (yes == true && context.mounted) {
          final result = await provider.remove(member);
          if (!context.mounted) return;
          _report(context, result);
        }
      case _MenuAction.reset:
        final choice = await _askNewPassword(context, member);
        if (choice == null || !context.mounted) return;
        final result = await provider.resetPassword(
          member,
          password: choice.isEmpty ? null : choice,
        );
        if (!context.mounted) return;
        if (!result.ok) {
          AppToast.error(context, result.error!);
          return;
        }
        await showCredentialsDialog(
          context,
          title: 'New password set',
          memberName: member.label,
          email: member.email,
          password: result.password ?? '',
        );
    }
  }
}

void _report(BuildContext context, TeamActionResult result) {
  if (result.error != null) {
    AppToast.error(context, result.error!);
  } else if (result.note != null) {
    AppToast.success(context, result.note!);
  }
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
}

/// Asks for a new password; blank means "generate one". Null = cancelled.
Future<String?> _askNewPassword(BuildContext context, TeamMember member) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Reset ${member.label}\'s password'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'They are signed out now. Leave this empty to have a password '
            'made for you.',
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'New password'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
          child: const Text('RESET'),
        ),
      ],
    ),
  );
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
            const Icon(
              Icons.cloud_off_rounded,
              size: AppSizes.logoTile,
              color: AppColors.disabledText,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(onPressed: onRetry, child: const Text('TRY AGAIN')),
          ],
        ),
      ),
    );
  }
}

/// A member the publisher removed: name, email, when, and a RESTORE button
/// (asks first) that brings the same account back.
class _RemovedCard extends StatelessWidget {
  const _RemovedCard({
    required this.member,
    required this.canRestore,
    this.why,
  });

  final TeamMember member;

  /// False while the period has ended or both seats are taken.
  final bool canRestore;

  /// Why it is off, shown under the button.
  final String? why;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TeamProvider>();
    final busy = provider.isBusy(member.id);
    final at = member.removedAt;
    return Container(
      key: Key('removed-${member.id}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Opacity(
                  opacity: 0.7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(member.label, style: AppTypography.titleMedium),
                      if (member.email != null)
                        Text(
                          member.email!,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      if (at != null)
                        Text(
                          'Removed on ${istDay(at)}',
                          style: AppTypography.caption,
                        ),
                    ],
                  ),
                ),
              ),
              const StatusPill(
                label: 'Removed',
                color: AppColors.secondaryText,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          OutlinedButton.icon(
            key: Key('restore-${member.id}'),
            onPressed: canRestore && !busy ? () => _restore(context) : null,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.restore_rounded),
            label: const Text('RESTORE'),
          ),
          if (why != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(why!, style: AppTypography.caption),
            ),
        ],
      ),
    );
  }

  Future<void> _restore(BuildContext context) async {
    final provider = context.read<TeamProvider>();
    final yes = await _confirm(
      context,
      title: 'Bring ${member.label} back?',
      body:
          '${member.label} will be able to sign in again with the password '
          'they had, and will take one of your team seats. Their past orders '
          'and book changes stay as they were.',
      action: 'BRING BACK',
    );
    if (yes != true || !context.mounted) return;
    final result = await provider.restore(member);
    if (!context.mounted) return;
    _report(context, result);
  }
}
