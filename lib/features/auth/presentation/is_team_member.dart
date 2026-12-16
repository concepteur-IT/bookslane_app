import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

/// Whether the signed-in account is a team member (not the shop owner).
/// Rebuilds the caller when that changes.
///
/// A screen shown with no [AuthProvider] above it (a test, a preview) is
/// treated as the owner's, which is the full-featured, safe-by-server default:
/// the server refuses a member's forbidden calls whatever the screen shows.
bool isTeamMember(BuildContext context) {
  try {
    return context.select<AuthProvider, bool>(
      (auth) => auth.user?.isMember ?? false,
    );
  } on ProviderNotFoundException {
    return false;
  }
}

/// The same answer, for use in a tap handler (where nothing may be watched).
bool readIsTeamMember(BuildContext context) {
  try {
    return context.read<AuthProvider>().user?.isMember ?? false;
  } on ProviderNotFoundException {
    return false;
  }
}
