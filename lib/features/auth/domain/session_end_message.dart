import 'package:bookslane_app/core/network/auth_error_codes.dart';

/// What to tell a person whose session the server ended, from the API's
/// `errorCode`. Never the server's own text: it is written for developers and
/// the app may be translated.
///
/// A null or unknown code still gets a message — being sent back to the login
/// screen with no explanation is the worst outcome.
String sessionEndMessage(String? errorCode) {
  switch (errorCode) {
    case AuthErrorCode.sessionReplaced:
      return 'You were signed out because your account was used on another device.';
    case AuthErrorCode.refreshReused:
      return 'For your security, please sign in again.';
    case AuthErrorCode.roleNotAllowed:
      return "This account can't use the app. Please contact support.";
    case AuthErrorCode.sessionEnded:
    case AuthErrorCode.sessionExpired:
    case AuthErrorCode.sessionRequired:
    default:
      return 'Your session has ended. Please sign in again.';
  }
}
