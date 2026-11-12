import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/pages/change_password_page.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

class _Repo implements AuthRepository {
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

  String? sent;
  AuthFailure? fail;

  @override
  Future<User> login({required String email, required String password}) async =>
      const User(id: '1', email: 'a@b.c', mustChangePassword: true);

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (fail != null) throw fail!;
    sent = '$currentPassword>$newPassword';
  }

  @override
  Future<void> logout() async {}

  @override
  Future<User?> restoreSession() async =>
      const User(id: '1', email: 'a@b.c', mustChangePassword: true);
}

Future<AuthProvider> _pump(WidgetTester tester, _Repo repo) async {
  final auth = AuthProvider(repo);
  await auth.bootstrap();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: auth,
      child: const MaterialApp(home: ChangePasswordPage(forced: true)),
    ),
  );
  return auth;
}

void main() {
  testWidgets('validates, submits and clears the must-change flag', (
    tester,
  ) async {
    final repo = _Repo();
    final auth = await _pump(tester, repo);
    expect(auth.user!.mustChangePassword, isTrue);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'temp-pass-1');
    await tester.enterText(fields.at(1), 'short');
    await tester.enterText(fields.at(2), 'short');
    await tester.tap(find.text('CHANGE PASSWORD'));
    await tester.pump();
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(repo.sent, isNull);

    await tester.enterText(fields.at(1), 'brand-new-9');
    await tester.enterText(fields.at(2), 'brand-new-0');
    await tester.tap(find.text('CHANGE PASSWORD'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await tester.enterText(fields.at(2), 'brand-new-9');
    await tester.tap(find.text('CHANGE PASSWORD'));
    await tester.pumpAndSettle();
    expect(repo.sent, 'temp-pass-1>brand-new-9');
    expect(auth.user!.mustChangePassword, isFalse);
  });

  testWidgets('keeps the flag and shows the server message on failure', (
    tester,
  ) async {
    final repo = _Repo()
      ..fail = const AuthFailure('Your current password is incorrect.');
    final auth = await _pump(tester, repo);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'wrong-pass-1');
    await tester.enterText(fields.at(1), 'brand-new-9');
    await tester.enterText(fields.at(2), 'brand-new-9');
    await tester.tap(find.text('CHANGE PASSWORD'));
    await tester.pumpAndSettle();

    expect(find.text('Your current password is incorrect.'), findsOneWidget);
    expect(auth.user!.mustChangePassword, isTrue);
  });
}
