import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/pages/team_page.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';

/// The way into the Team screen, shown on the Profile tab.
///
/// Draws nothing until the server says there is a team to manage: the feature
/// is off (`team` is null), the account is not the publisher, or the request
/// failed. A member never sees it; the server would refuse them anyway.
class TeamEntryCard extends StatefulWidget {
  const TeamEntryCard({super.key});

  @override
  State<TeamEntryCard> createState() => _TeamEntryCardState();
}

class _TeamEntryCardState extends State<TeamEntryCard> {
  TeamStatus? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await context.read<TeamRepository>().fetchStatus();
      if (mounted) setState(() => _status = status);
    } on Object {
      // Optional entry: stay hidden rather than show an error on Profile.
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (status == null || !status.isPublisher) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        child: InkWell(
          key: const Key('team-entry'),
          borderRadius: AppRadius.lgAll,
          onTap: () async {
            await Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const TeamPage()));
            if (mounted) _load();
          },
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: AppRadius.lgAll,
              boxShadow: AppShadows.card,
            ),
            child: Row(
              children: [
                const Icon(Icons.groups_rounded, color: AppColors.brandPrimary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Team', style: AppTypography.titleMedium),
                      Text(
                        teamHeadline(status),
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
