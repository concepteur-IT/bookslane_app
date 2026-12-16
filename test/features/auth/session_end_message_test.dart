import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/features/auth/domain/session_end_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each reason has the agreed wording', () {
    expect(
      sessionEndMessage(AuthErrorCode.sessionReplaced),
      'You were signed out because your account was used on another device.',
    );
    expect(
      sessionEndMessage(AuthErrorCode.refreshReused),
      'For your security, please sign in again.',
    );
    expect(
      sessionEndMessage(AuthErrorCode.roleNotAllowed),
      "This account can't use the app. Please contact support.",
    );
    for (final code in [
      AuthErrorCode.sessionEnded,
      AuthErrorCode.sessionExpired,
      AuthErrorCode.sessionRequired,
    ]) {
      expect(
        sessionEndMessage(code),
        'Your session has ended. Please sign in again.',
        reason: code,
      );
    }
  });

  test('a team member is told whom to ask', () {
    expect(
      sessionEndMessage(AuthErrorCode.teamTrialEnded, isMember: true),
      "Your shop's free team period has ended. Please ask the shop owner.",
    );
    expect(
      sessionEndMessage(AuthErrorCode.workerSuspended, isMember: true),
      'Your access was turned off by the shop owner.',
    );
    // The owner's Log out button ends the session as SESSION_ENDED.
    expect(
      sessionEndMessage(AuthErrorCode.sessionEnded, isMember: true),
      'You were logged out by the shop owner.',
    );
    // Someone who is not a team member is never told to ask a shop owner.
    expect(
      sessionEndMessage(AuthErrorCode.sessionEnded),
      'Your session has ended. Please sign in again.',
    );
  });

  test('a second phone is refused with the agreed wording', () {
    expect(
      signedInElsewhereMessage,
      startsWith('You are already signed in on another device. Please log out from that device first.'),
    );
  });

  test('no reason, or one we do not know, still gets a plain message', () {
    const fallback = 'Your session has ended. Please sign in again.';
    expect(sessionEndMessage(null), fallback);
    expect(sessionEndMessage('SOMETHING_NEW'), fallback);
  });

  test('never shows paid-plan wording', () {
    final all = [
      ...AuthErrorCode.sessionEnding,
      AuthErrorCode.roleNotAllowed,
      null,
    ].map((c) => sessionEndMessage(c, isMember: true)).join(' ').toLowerCase();
    final signIn = '$signedInElsewhereMessage $ownerInactiveMessage'.toLowerCase();
    for (final word in ['upgrade', 'subscribe', 'price', 'plan', 'pay']) {
      expect('$all $signIn'.contains(word), isFalse, reason: word);
    }
  });
}
