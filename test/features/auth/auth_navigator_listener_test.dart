import 'package:bookslane_app/core/network/upgrade_required_notifier.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/auth/presentation/widgets/auth_navigator_listener.dart';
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

  @override
  Future<User> login({required String email, required String password}) async =>
      User(id: '5', email: email);
  @override
  Future<void> logout() async {}
  @override
  Future<User?> restoreSession() async => null;
}

void main() {
  late AuthProvider auth;
  late UpgradeRequiredNotifier upgrade;
  late GlobalKey<NavigatorState> navigatorKey;

  /// A root screen, with a screen and a dialog pushed over it — what a user deep
  /// in a checkout looks like.
  Future<void> pumpDeepInTheApp(WidgetTester tester) async {
    auth = AuthProvider(FakeRepo());
    upgrade = UpgradeRequiredNotifier();
    navigatorKey = GlobalKey<NavigatorState>();
    await auth.login(email: 'a@b.c', password: 'hunter22');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<UpgradeRequiredNotifier>.value(value: upgrade),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) =>
              AuthNavigatorListener(navigatorKey: navigatorKey, child: child!),
          home: const Text('root'),
        ),
      ),
    );

    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('checkout')),
    );
    await tester.pumpAndSettle();
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('payment')),
    );
    await tester.pumpAndSettle();
    expect(find.text('payment'), findsOneWidget);
  }

  testWidgets('the session ending pops every pushed screen back to the root', (
    tester,
  ) async {
    await pumpDeepInTheApp(tester);

    auth.onSessionExpired('SESSION_REPLACED');
    await tester.pumpAndSettle();

    expect(find.text('payment'), findsNothing);
    expect(find.text('checkout'), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('a deliberate sign-out does the same', (tester) async {
    await pumpDeepInTheApp(tester);

    await auth.logout();
    await tester.pumpAndSettle();

    expect(find.text('root'), findsOneWidget);
    expect(find.text('payment'), findsNothing);
  });

  testWidgets('an update requirement pops pushed screens too', (tester) async {
    await pumpDeepInTheApp(tester);

    upgrade.report('1.2.0');
    await tester.pumpAndSettle();

    expect(find.text('payment'), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('ordinary navigation while signed in is left alone', (
    tester,
  ) async {
    await pumpDeepInTheApp(tester);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    expect(find.text('checkout'), findsOneWidget);
    expect(auth.isAuthenticated, isTrue);
  });
}
