import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/team/domain/team.dart';

/// Days before the end of the free period at which the banner appears.
const int teamBannerDays = 14;

/// Loads where the free team period stands, for the banner. Quiet by design:
/// when it cannot be read, there is simply no banner.
class TeamBannerController extends ChangeNotifier {
  TeamBannerController(this._repository);

  final TeamRepository _repository;
  TeamStatus? _status;
  bool _disposed = false;

  TeamStatus? get status => _status;

  Future<void> load() async {
    try {
      final status = await _repository.fetchStatus();
      if (_disposed) return;
      _status = status;
      notifyListeners();
    } on ApiFailure {
      // No banner is better than an error on the home screen.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The text, or null when nothing should be said: only a live free period in
/// its last [teamBannerDays] days. Says nothing about money.
String? teamBannerText(TeamStatus? status) {
  if (status == null || status.state != TeamState.trial) return null;
  final n = status.daysLeft;
  if (n < 0 || n > teamBannerDays) return null;
  return switch (n) {
    0 => 'Free team access ends today',
    1 => 'Free team access ends tomorrow',
    _ => 'Free team access ends in $n days',
  };
}

/// "Free team access ends in 3 days" — for the publisher **and** their team.
class TeamBanner extends StatelessWidget {
  const TeamBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final text = teamBannerText(context.watch<TeamBannerController>().status);
    if (text == null) return const SizedBox.shrink();

    return Container(
      key: const Key('team-banner'),
      width: double.infinity,
      color: AppColors.brandSoftBackground,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: AppSizes.iconSm,
            color: AppColors.brandPrimary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(text, style: AppTypography.bodySmall)),
        ],
      ),
    );
  }
}
