import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/pages/login_page.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class FakeRepo implements AuthRepository {
  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<String> verifyResetOtp({
    required String email,
    required String otp,
  }) async => 'token';

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  AuthFailure? loginFailure;

  @override
  Future<User> login({required String email, required String password}) async {
    if (loginFailure != null) throw loginFailure!;
    return User(id: '5', email: email);
  }

  @override
  Future<void> logout() async {}

  @override
  Future<User?> restoreSession() async => null;
}

/// A widget test on a tall screen: the sign-in button sits below the fold of
/// the default 800x600 test surface.
void tallTest(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await body(tester);
  });
}

void main() {
  const noticeKey = Key('session-notice');

  /// A signed-in provider, then the login page on top of it as AuthGate would.
  Future<(AuthProvider, FakeRepo)> pumpLogin(WidgetTester tester) async {
    final repo = FakeRepo();
    final auth = AuthProvider(repo);
    await auth.login(email: 'anna@bookslane.com', password: 'hunter2');
    return (auth, repo);
  }

  Widget host(AuthProvider auth) => ChangeNotifierProvider<AuthProvider>.value(
    value: auth,
    child: const MaterialApp(home: LoginPage()),
  );

  tallTest(
    'another device signed in: says so, keeps the email, empties the password',
    (tester) async {
      final (auth, _) = await pumpLogin(tester);
      auth.onSessionExpired(AuthErrorCode.sessionReplaced);

      await tester.pumpWidget(host(auth));

      expect(find.byKey(noticeKey), findsOneWidget);
      expect(
        find.text(
          'You were signed out because your account was used on another device.',
        ),
        findsOneWidget,
      );
      final fields = tester
          .widgetList<TextField>(find.byType(TextField))
          .toList();
      expect(fields[0].controller!.text, 'anna@bookslane.com');
      expect(fields[1].controller!.text, isEmpty);
    },
  );

  tallTest('each reason shows its own wording', (tester) async {
    const expected = {
      AuthErrorCode.refreshReused: 'For your security, please sign in again.',
      AuthErrorCode.sessionEnded:
          'Your session has ended. Please sign in again.',
      AuthErrorCode.sessionExpired:
          'Your session has ended. Please sign in again.',
      AuthErrorCode.roleNotAllowed:
          "This account can't use the app. Please contact support.",
    };
    for (final entry in expected.entries) {
      final (auth, _) = await pumpLogin(tester);
      auth.onSessionExpired(entry.key);
      await tester.pumpWidget(host(auth));
      expect(find.text(entry.value), findsOneWidget, reason: entry.key);
    }
  });

  tallTest('a session that ended for no stated reason still explains itself', (
    tester,
  ) async {
    final (auth, _) = await pumpLogin(tester);
    auth.onSessionExpired();

    await tester.pumpWidget(host(auth));

    expect(
      find.text('Your session has ended. Please sign in again.'),
      findsOneWidget,
    );
  });

  tallTest('Dismiss removes the notice', (tester) async {
    final (auth, _) = await pumpLogin(tester);
    auth.onSessionExpired(AuthErrorCode.sessionReplaced);
    await tester.pumpWidget(host(auth));

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pump();

    expect(find.byKey(noticeKey), findsNothing);
    expect(auth.sessionEnded, isFalse);
  });

  tallTest('a deliberate sign-out shows no notice and keeps no email', (
    tester,
  ) async {
    final (auth, _) = await pumpLogin(tester);
    await auth.logout();

    await tester.pumpWidget(host(auth));

    expect(find.byKey(noticeKey), findsNothing);
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields[0].controller!.text, isEmpty);
  });

  tallTest('a fresh start shows no notice', (tester) async {
    final auth = AuthProvider(FakeRepo());
    await tester.pumpWidget(host(auth));
    expect(find.byKey(noticeKey), findsNothing);
  });

  tallTest('signing in again clears the notice', (tester) async {
    final (auth, _) = await pumpLogin(tester);
    auth.onSessionExpired(AuthErrorCode.sessionReplaced);
    await tester.pumpWidget(host(auth));

    await tester.enterText(find.byType(TextField).at(1), 'hunter22');
    await tester.tap(find.text('SIGN IN'));
    await tester.pumpAndSettle();

    expect(auth.sessionEnded, isFalse);
    expect(auth.isAuthenticated, isTrue);
  });

  tallTest('a role that may not use the app is a toast, not a notice', (
    tester,
  ) async {
    final repo = FakeRepo()
      ..loginFailure = const AuthFailure(
        "This account can't use the app. Please contact support.",
        kind: AuthFailureKind.roleNotAllowed,
      );
    final auth = AuthProvider(repo);
    await tester.pumpWidget(host(auth));

    await tester.enterText(find.byType(TextField).at(0), 'admin@bookslane.com');
    await tester.enterText(find.byType(TextField).at(1), 'hunter22');
    await tester.tap(find.text('SIGN IN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.text("This account can't use the app. Please contact support."),
      findsOneWidget,
    );
    expect(find.byKey(noticeKey), findsNothing);
  });

  tallTest(
    'an out-of-date build gets no error toast (the update page covers it)',
    (tester) async {
      final repo = FakeRepo()
        ..loginFailure = const AuthFailure(
          'Please update Bookslane to continue.',
          kind: AuthFailureKind.upgradeRequired,
        );
      final auth = AuthProvider(repo);
      await tester.pumpWidget(host(auth));

      await tester.enterText(
        find.byType(TextField).at(0),
        'anna@bookslane.com',
      );
      await tester.enterText(find.byType(TextField).at(1), 'hunter22');
      await tester.tap(find.text('SIGN IN'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(SnackBar), findsNothing);
    },
  );
}
