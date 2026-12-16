import 'package:bookslane_app/core/network/auth_error_codes.dart';

/// What to tell a person whose session the server ended, from the API's
/// `errorCode`. Never the server's own text: it is written for developers and
/// the app may be translated.
///
/// A null or unknown code still gets a message — being sent back to the login
/// screen with no explanation is the worst outcome.
///
/// [isMember] is a team member: for them an ended session usually means the
/// shop owner did it, and the message says whom to ask.
String sessionEndMessage(String? errorCode, {bool isMember = false}) {
  switch (errorCode) {
    case AuthErrorCode.sessionReplaced:
      return 'You were signed out because your account was used on another device.';
    case AuthErrorCode.refreshReused:
      return 'For your security, please sign in again.';
    case AuthErrorCode.roleNotAllowed:
      return "This account can't use the app. Please contact support.";
    case AuthErrorCode.teamTrialEnded:
      return teamTrialEndedMessage;
    case AuthErrorCode.workerSuspended:
      return workerSuspendedMessage;
    case AuthErrorCode.sessionEnded:
      // The shop owner's Log out button (or an admin) ended it.
      return isMember
          ? 'You were logged out by the shop owner.'
          : 'Your session has ended. Please sign in again.';
    case AuthErrorCode.sessionExpired:
    case AuthErrorCode.sessionRequired:
    default:
      return 'Your session has ended. Please sign in again.';
  }
}

/// Also what a sign-in attempt says when the free period is over.
const String teamTrialEndedMessage =
    "Your shop's free team period has ended. Please ask the shop owner.";

const String workerSuspendedMessage =
    'Your access was turned off by the shop owner.';

/// A second phone was refused. Said to everyone, because the sign-in screen
/// does not yet know who is signing in: team members can also ask the owner.
const String signedInElsewhereMessage =
    'You are already signed in on another device. Please log out from that '
    'device first. Team members can also ask the shop owner to log them out.';

const String ownerInactiveMessage =
    "This shop's account is not active. Please ask the shop owner.";
