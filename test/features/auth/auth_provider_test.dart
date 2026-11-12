import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';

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

  FakeRepo({this.user = const User(id: '5', email: 'a@b.c')});

  final User? user;
  Future<void> Function()? onLogout;

  @override
  Future<User> login({required String email, required String password}) async =>
      user!;

  @override
  Future<void> logout() async => onLogout?.call();

  @override
  Future<User?> restoreSession() async => user;
}

void main() {
  Future<AuthProvider> signedIn([FakeRepo? repo]) async {
    final p = AuthProvider(repo ?? FakeRepo());
    await p.login(email: 'a@b.c', password: 'hunter2');
    return p;
  }

  test('the API ending the session signs out and remembers why', () async {
    final p = await signedIn();

    p.onSessionExpired(AuthErrorCode.sessionReplaced);

    expect(p.status, AuthStatus.unauthenticated);
    expect(p.sessionEndCode, AuthErrorCode.sessionReplaced);
  });

  test('a session that ends without a reason leaves the code null', () async {
    final p = await signedIn();
    p.onSessionExpired();
    expect(p.status, AuthStatus.unauthenticated);
    expect(p.sessionEnded, isTrue, reason: 'still worth telling the person');
    expect(p.sessionEndCode, isNull);
  });

  test('the reason is kept until acknowledged, then dropped', () async {
    final p = await signedIn();
    p.onSessionExpired(AuthErrorCode.refreshReused);
    var notified = 0;
    p.addListener(() => notified++);

    p.acknowledgeSessionEnd();

    expect(p.sessionEndCode, isNull);
    expect(notified, 1);
    p.acknowledgeSessionEnd(); // nothing to do the second time
    expect(notified, 1);
  });

  test('signing in again clears an old reason', () async {
    final p = await signedIn();
    p.onSessionExpired(AuthErrorCode.sessionEnded);

    await p.login(email: 'a@b.c', password: 'hunter2');

    expect(p.isAuthenticated, isTrue);
    expect(p.sessionEndCode, isNull);
  });

  test('a deliberate sign-out is never reported as "ended on us"', () async {
    final repo = FakeRepo();
    final p = await signedIn(repo);
    // While the logout call is in flight the network layer may report the
    // already-dead session; that must not become a message.
    repo.onLogout = () async => p.onSessionExpired(AuthErrorCode.sessionEnded);

    await p.logout();

    expect(p.status, AuthStatus.unauthenticated);
    expect(p.sessionEndCode, isNull);
  });

  test('a repeat report once signed out changes nothing', () async {
    final p = await signedIn();
    p.onSessionExpired(AuthErrorCode.sessionReplaced);
    p.onSessionExpired(AuthErrorCode.sessionEnded);
    expect(p.sessionEndCode, AuthErrorCode.sessionReplaced);
  });

  test('bootstrap can record why startup found no session', () async {
    final p = AuthProvider(FakeRepo(user: null));
    // restoreSession hits a dead session -> the interceptor reports it first.
    p.onSessionExpired(AuthErrorCode.sessionReplaced);
    await p.bootstrap();
    expect(p.status, AuthStatus.unauthenticated);
    expect(p.sessionEndCode, AuthErrorCode.sessionReplaced);
  });

  test('the email is remembered for the login form, but not after a deliberate logout', () async {
    final p = await signedIn(
      FakeRepo(
        user: const User(id: '5', email: 'anna@bookslane.com'),
      ),
    );
    p.onSessionExpired(AuthErrorCode.sessionReplaced);
    expect(p.rememberedEmail, 'anna@bookslane.com');

    final q = await signedIn(
      FakeRepo(
        user: const User(id: '5', email: 'anna@bookslane.com'),
      ),
    );
    await q.logout();
    expect(q.rememberedEmail, isNull);
    expect(q.sessionEnded, isFalse);
  });

  test(
    'signing in again forgets the remembered email and the notice',
    () async {
      final p = await signedIn();
      p.onSessionExpired(AuthErrorCode.sessionEnded);
      await p.login(email: 'a@b.c', password: 'hunter2');
      expect(p.rememberedEmail, isNull);
      expect(p.sessionEnded, isFalse);
    },
  );
}
