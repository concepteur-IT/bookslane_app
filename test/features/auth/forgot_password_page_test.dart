import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

class _Repo implements AuthRepository {
  final calls = <String>[];
  AuthFailure? otpFailure;

  @override
  Future<void> requestPasswordReset(String email) async =>
      calls.add('request:$email');

  @override
  Future<String> verifyResetOtp({
    required String email,
    required String otp,
  }) async {
    if (otpFailure != null) throw otpFailure!;
    calls.add('verify:$email:$otp');
    return 'tok';
  }

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async => calls.add('reset:$resetToken:$newPassword');

  @override
  Future<User> login({required String email, required String password}) async =>
      throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> logout() async {}

  @override
  Future<User?> restoreSession() async => null;
}

Future<void> _pump(WidgetTester tester, _Repo repo) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AuthProvider(repo),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ForgotPasswordPage(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('email → otp → new password → back to sign-in', (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);

    await tester.enterText(find.byType(TextFormField), 'pub@example.com');
    await tester.tap(find.text('SEND CODE'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.textContaining('Resend code in'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '12');
    await tester.tap(find.text('VERIFY'));
    await tester.pump();
    expect(find.text('Enter the 6-digit code'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '123456');
    await tester.tap(find.text('VERIFY'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a new password'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'brand-new-9');
    await tester.enterText(fields.at(1), 'brand-new-9');
    await tester.tap(find.text('RESET PASSWORD'));
    await tester.pumpAndSettle();

    expect(repo.calls, [
      'request:pub@example.com',
      'verify:pub@example.com:123456',
      'reset:tok:brand-new-9',
    ]);
    expect(find.text('open'), findsOneWidget); // popped back
    expect(
      find.text('Password reset. Sign in with your new password.'),
      findsOneWidget,
    );
  });

  testWidgets('a wrong code shows the server message and stays put', (
    tester,
  ) async {
    final repo = _Repo()
      ..otpFailure = const AuthFailure(
        'That code is not correct.',
        code: 'OTP_INVALID',
      );
    await _pump(tester, repo);
    await tester.enterText(find.byType(TextFormField), 'pub@example.com');
    await tester.tap(find.text('SEND CODE'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '000000');
    await tester.tap(find.text('VERIFY'));
    await tester.pumpAndSettle();

    expect(find.text('That code is not correct.'), findsOneWidget);
    expect(find.text('Enter the code'), findsOneWidget);
  });
}
