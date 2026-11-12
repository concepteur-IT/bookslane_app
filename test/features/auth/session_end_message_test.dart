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
    ].map(sessionEndMessage).join(' ').toLowerCase();
    for (final word in ['upgrade', 'subscribe', 'price', 'plan', 'pay']) {
      expect(all.contains(word), isFalse, reason: word);
    }
  });
}
