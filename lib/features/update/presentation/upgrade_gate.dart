import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/network/upgrade_required_notifier.dart';
import 'package:bookslane_app/features/update/presentation/update_required_page.dart';

/// Shows [child] normally, and the full-screen update page instead as soon as
/// any request has been refused with 426. Sits above the auth gate, so it also
/// covers the login screen and a signed-in app.
class UpgradeGate extends StatelessWidget {
  const UpgradeGate({super.key, required this.child, this.storeUrl});

  final Widget child;

  /// Override for tests; normally the link configured for this platform.
  final String? storeUrl;

  @override
  Widget build(BuildContext context) {
    final upgrade = context.watch<UpgradeRequiredNotifier>();
    if (!upgrade.isRequired) return child;

    return UpdateRequiredPage(
      minVersion: upgrade.minVersion,
      storeUrl:
          storeUrl ??
          StoreLinks.forPlatform(defaultTargetPlatform, isWeb: kIsWeb),
    );
  }
}
