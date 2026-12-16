import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/auth_error_codes.dart';

/// Plain-language text for the team screens. Switches on `errorCode`, never on
/// the server's wording, so a reworded or translated server message cannot
/// change what the app says.
String teamMessage(ApiFailure failure) {
  return switch (failure.errorCode) {
    AuthErrorCode.emailInUse =>
      'That email already has an account. Use a different email address.',
    AuthErrorCode.seatLimit =>
      'You already have the maximum number of team members. Suspend or '
          'remove one to add another.',
    AuthErrorCode.teamTrialEnded =>
      'The free team period has ended. Contact support to continue.',
    AuthErrorCode.teamDisabled => 'Team members are not available yet.',
    AuthErrorCode.weakPassword =>
      'The password must be 8–72 characters with a letter and a number.',
    AuthErrorCode.workerNotFound =>
      'That team member no longer exists. Pull down to refresh the list.',
    AuthErrorCode.ownerInactive => 'Your account cannot have team members.',
    _ => failure.message,
  };
}

/// The one line shown in place of the Add button once the period is over.
/// No price and no payment link — see the store-policy note in the plan.
const String teamEndedHelp =
    'Your free team period has ended. Only your own account can sign in. '
    'Contact support to continue using team members.';
