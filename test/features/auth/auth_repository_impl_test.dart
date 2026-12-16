import 'dart:convert';
import 'dart:typed_data';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/device/device_identity.dart';
import 'package:bookslane_app/core/network/auth_interceptor.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/storage/token_storage.dart';
import 'package:bookslane_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:bookslane_app/features/auth/data/models/login_response.dart';
import 'package:bookslane_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/session_end_message.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeTokenStorage implements TokenStorage {
  String? access;
  String? refresh;

  @override
  Future<String?> readAccessToken() async => access;

  @override
  Future<String?> readRefreshToken() async => refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.body, {this.status = 200});

  final Map<String, dynamic> body;
  final int status;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// The exact payload apps/app-api returns (LoginResponseDto).
Map<String, dynamic> loginPayload({Object id = 'c7f1-8a2b-uuid'}) => {
  'access_token': 'access-1',
  'refresh_token': 'refresh-1',
  'token_type': 'Bearer',
  'expires_in': 900,
  'user': {'id': id, 'email': 'anna@bookslane.com'},
};

void main() {
  ({AuthRepositoryImpl repo, FakeTokenStorage store, FakeAdapter adapter})
  build(Map<String, dynamic> body, {int status = 200, DeviceIdentity? device}) {
    final store = FakeTokenStorage();
    final adapter = FakeAdapter(body, status: status);
    final api = ApiClient(
      config: AppConfig.current.copyWith(enableLogging: false),
      storage: store,
    );
    api.dio.httpClientAdapter = adapter;

    return (
      repo: AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSource(apiClient: api),
        tokenStorage: store,
        device: device,
      ),
      store: store,
      adapter: adapter,
    );
  }

  group('login', () {
    test('parses the real app-api payload and returns the user', () async {
      final t = build(loginPayload());

      final user = await t.repo.login(
        email: 'anna@bookslane.com',
        password: 'hunter2',
      );

      expect(user.id, 'c7f1-8a2b-uuid');
      expect(user.email, 'anna@bookslane.com');
      expect(user.name, isNull); // AppUserDto has no name
      expect(user.displayName, 'anna@bookslane.com');
    });

    test('persists the token pair', () async {
      final t = build(loginPayload());

      await t.repo.login(email: 'anna@bookslane.com', password: 'hunter2');

      expect(t.store.access, 'access-1');
      expect(t.store.refresh, 'refresh-1');
    });

    test('posts the credentials to /auth/login', () async {
      final t = build(loginPayload());

      await t.repo.login(email: 'anna@bookslane.com', password: 'hunter2');

      final request = t.adapter.requests.single;
      expect(request.path, ApiEndpoints.login);
      expect(request.data, {
        'email': 'anna@bookslane.com',
        'password': 'hunter2',
      });
    });

    test('sends the device fields so the API can enforce one device', () async {
      const device = DeviceIdentity(
        deviceId: 'install-id-1234',
        platform: 'macos',
        deviceName: 'MacBookPro18,3',
        appVersion: '1.0.0+7',
      );
      final t = build(loginPayload(), device: device);

      await t.repo.login(email: 'anna@bookslane.com', password: 'hunter2');

      expect(t.adapter.requests.single.data, {
        'email': 'anna@bookslane.com',
        'password': 'hunter2',
        'device_id': 'install-id-1234',
        'platform': 'macos',
        'device_name': 'MacBookPro18,3',
        'app_version': '1.0.0+7',
      });
    });

    test('a second device is refused with the one-device message', () async {
      final t = build({
        'statusCode': 409,
        'message': 'developer text that must not be shown',
        'errorCode': 'SESSION_ACTIVE_ELSEWHERE',
      }, status: 409);

      await expectLater(
        t.repo.login(email: 'a@b.com', password: 'hunter2'),
        throwsA(
          isA<AuthFailure>()
              .having((f) => f.kind, 'kind', AuthFailureKind.activeElsewhere)
              .having(
                (f) => f.message,
                'message',
                signedInElsewhereMessage,
              ),
        ),
      );
      // Nothing was stored: this device did not get a session.
      expect(t.store.access, isNull);
    });

    test('a team member sees who to ask, from the code and not the server text', () async {
      for (final (code, text) in [
        ('TEAM_TRIAL_ENDED', teamTrialEndedMessage),
        ('WORKER_SUSPENDED', workerSuspendedMessage),
        ('OWNER_INACTIVE', ownerInactiveMessage),
      ]) {
        final t = build({
          'statusCode': 403,
          'message': 'developer text that must not be shown',
          'errorCode': code,
        }, status: 403);
        await expectLater(
          t.repo.login(email: 'm@b.com', password: 'hunter2'),
          throwsA(
            isA<AuthFailure>()
                .having((f) => f.kind, 'kind', AuthFailureKind.memberBlocked)
                .having((f) => f.message, 'message', text)
                .having((f) => f.code, 'code', code),
          ),
          reason: code,
        );
        expect(t.store.access, isNull);
      }
    });

    test('the signed-in user carries the role and the shop it belongs to', () async {
      final t = build({
        ...loginPayload(),
        'user': {'id': '11', 'email': 'asha@x.com', 'role': 'worker', 'owner_id': '5'},
      });
      final user = await t.repo.login(email: 'asha@x.com', password: 'hunter2');
      expect(user.isMember, isTrue);
      expect(user.ownerId, '5');
      // Older servers send neither: a publisher, as before.
      final old = await build(loginPayload()).repo.login(email: 'a@b.com', password: 'hunter2');
      expect(old.isMember, isFalse);
      expect(old.role, 'publisher');
    });

    test('a role that may not use the app gets the fixed wording', () async {
      final t = build({
        'statusCode': 403,
        'message': 'This account cannot use the app.',
        'errorCode': 'ROLE_NOT_ALLOWED',
      }, status: 403);

      await expectLater(
        t.repo.login(email: 'admin@bookslane.com', password: 'hunter2'),
        throwsA(
          isA<AuthFailure>()
              .having((f) => f.kind, 'kind', AuthFailureKind.roleNotAllowed)
              .having(
                (f) => f.message,
                'message',
                "This account can't use the app. Please contact support.",
              ),
        ),
      );
      expect(t.store.access, isNull);
    });

    test('426 becomes an upgradeRequired failure, nothing stored', () async {
      final t = build({
        'statusCode': 426,
        'message': 'update',
        'errorCode': 'UPGRADE_REQUIRED',
        'min_version': '1.2.0',
      }, status: 426);

      await expectLater(
        t.repo.login(email: 'anna@bookslane.com', password: 'hunter2'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.kind,
            'kind',
            AuthFailureKind.upgradeRequired,
          ),
        ),
      );
      expect(t.store.access, isNull);
    });

    test('maps a 401 to a friendly failure and stores nothing', () async {
      final t = build({'message': 'Invalid credentials'}, status: 401);

      await expectLater(
        t.repo.login(email: 'anna@bookslane.com', password: 'wrong'),
        throwsA(
          isA<AuthFailure>()
              .having((f) => f.kind, 'kind', AuthFailureKind.invalidCredentials)
              .having(
                (f) => f.message,
                'message',
                'Incorrect email or password.',
              ),
        ),
      );
      expect(t.store.access, isNull);
    });

    test('maps a 500 to a server failure', () async {
      final t = build({'message': 'boom'}, status: 500);

      await expectLater(
        t.repo.login(email: 'anna@bookslane.com', password: 'hunter2'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.kind,
            'kind',
            AuthFailureKind.server,
          ),
        ),
      );
    });
  });

  group('user id accepts either type', () {
    test('string id passes through', () async {
      final t = build(loginPayload(id: 'c7f1-8a2b-uuid'));
      final user = await t.repo.login(email: 'a@b.c', password: 'hunter2');
      expect(user.id, 'c7f1-8a2b-uuid');
    });

    test('numeric id is normalised to its digits', () async {
      final t = build(loginPayload(id: 7));
      final user = await t.repo.login(email: 'a@b.c', password: 'hunter2');
      expect(user.id, '7');
    });

    test('7 and "7" produce equal users', () {
      expect(
        User(id: User.parseId(7), email: 'a@b.c'),
        User(id: User.parseId('7'), email: 'a@b.c'),
      );
    });

    test('an unusable id fails loudly at the edge', () {
      expect(() => User.parseId(null), throwsFormatException);
      expect(() => User.parseId({'nested': 1}), throwsFormatException);
    });
  });

  group('logout', () {
    test('tells the API first, then clears the tokens', () async {
      final t = build({});
      t.store.access = 'a';
      t.store.refresh = 'r';

      await t.repo.logout();

      expect(t.adapter.requests.single.path, ApiEndpoints.logout);
      expect(t.adapter.requests.single.headers['Authorization'], 'Bearer a');
      expect(t.store.access, isNull);
      expect(t.store.refresh, isNull);
    });

    test('never triggers a token refresh and has short timeouts', () async {
      final t = build({'message': 'Unauthorized'}, status: 401);
      t.store.access = 'stale';
      t.store.refresh = 'r';

      await t.repo.logout();

      // One request only: a 401 here just means "already signed out".
      expect(t.adapter.requests, hasLength(1));
      expect(
        t.adapter.requests.single.extra[AuthInterceptor.skipRefreshFlag],
        isTrue,
      );
      expect(t.adapter.requests.single.sendTimeout, const Duration(seconds: 5));
      expect(
        t.adapter.requests.single.receiveTimeout,
        const Duration(seconds: 5),
      );
      expect(t.store.access, isNull);
    });

    test('still signs out locally when the server cannot be reached', () async {
      final t = build({'message': 'boom'}, status: 500);
      t.store.access = 'a';
      t.store.refresh = 'r';

      await t.repo.logout();

      expect(t.store.access, isNull);
      expect(t.store.refresh, isNull);
    });
  });

  group('LoginResponse session', () {
    test('reads the session summary', () {
      final response = LoginResponse.fromJson({
        'access_token': 'a',
        'refresh_token': 'r',
        'user': {'id': 1, 'email': 'a@b.c'},
        'session': {
          'device_name': 'Pixel 7',
          'since': '2026-10-28T11:13:38.160Z',
        },
      });

      expect(response.session?.deviceName, 'Pixel 7');
      expect(
        response.session?.since,
        DateTime.utc(2026, 10, 28, 11, 13, 38, 160),
      );
      expect(response.session!.since!.isUtc, isTrue);
    });

    test('an older server with no session still parses', () {
      final response = LoginResponse.fromJson({
        'access_token': 'a',
        'refresh_token': 'r',
        'user': {'id': 1, 'email': 'a@b.c'},
      });
      expect(response.session, isNull);
    });
  });

  group('LoginResponse', () {
    test('tolerates a missing token_type and expires_in', () {
      final response = LoginResponse.fromJson({
        'access_token': 'a',
        'refresh_token': 'r',
        'user': {'id': 1, 'email': 'a@b.c'},
      });

      expect(response.tokenType, 'Bearer');
      expect(response.expiresIn, isNull);
      expect(response.user.id, '1');
    });

    test('rejects a payload with no user', () {
      expect(
        () =>
            LoginResponse.fromJson({'access_token': 'a', 'refresh_token': 'r'}),
        throwsFormatException,
      );
    });
  });
}
