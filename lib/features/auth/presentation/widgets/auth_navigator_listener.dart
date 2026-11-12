import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/upgrade_required_notifier.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

/// Takes the user back to the root the moment they are signed out, or told to
/// update.
///
/// `AuthGate` swaps the screen underneath, but screens the user had pushed on
/// top (a cart, a checkout, a dialog) would stay visible over the login page.
/// When the session is ended elsewhere — another device signed in — that would
/// leave them on a screen whose every request now fails. This pops them all.
/// The same goes for the update page: it sits at the root, so anything pushed
/// over it must go.
class AuthNavigatorListener extends StatefulWidget {
  const AuthNavigatorListener({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AuthNavigatorListener> createState() => _AuthNavigatorListenerState();
}

class _AuthNavigatorListenerState extends State<AuthNavigatorListener> {
  late final AuthProvider _auth;
  late final UpgradeRequiredNotifier _upgrade;
  AuthStatus? _previousStatus;
  bool _upgradeShown = false;

  @override
  void initState() {
    super.initState();
    _auth = context.read<AuthProvider>();
    _upgrade = context.read<UpgradeRequiredNotifier>();
    _previousStatus = _auth.status;
    _upgradeShown = _upgrade.isRequired;
    _auth.addListener(_onAuthChanged);
    _upgrade.addListener(_onUpgradeChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _upgrade.removeListener(_onUpgradeChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final status = _auth.status;
    final signedOutNow =
        status == AuthStatus.unauthenticated &&
        _previousStatus != AuthStatus.unauthenticated;
    _previousStatus = status;

    if (signedOutNow) _popToRoot();
  }

  void _onUpgradeChanged() {
    final becameRequired = _upgrade.isRequired && !_upgradeShown;
    _upgradeShown = _upgrade.isRequired;

    if (becameRequired) _popToRoot();
  }

  void _popToRoot() =>
      widget.navigatorKey.currentState?.popUntil((route) => route.isFirst);

  @override
  Widget build(BuildContext context) => widget.child;
}
