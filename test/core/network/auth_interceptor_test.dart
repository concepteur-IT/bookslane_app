import 'dart:convert';
import 'dart:typed_data';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/device/device_identity.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/auth_error_codes.dart';
import 'package:bookslane_app/core/network/auth_interceptor.dart';
import 'package:bookslane_app/core/storage/token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tokens in a map — no platform channels, so this runs in a plain unit test.
class FakeTokenStorage implements TokenStorage {
  FakeTokenStorage({this.access, this.refresh});

  String? access;
  String? refresh;
  int clearCount = 0;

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
    clearCount++;
  }
}

/// Stands in for the network. Records every request and answers from a script.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.respond);

  final ResponseBody Function(RequestOptions options) respond;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(Map<String, dynamic> body, int status) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  final config = AppConfig.current.copyWith(enableLogging: false);

  /// A Dio wired exactly like ApiClient's, but talking to [adapter] instead of
  /// the network. The refresh client shares the adapter so both calls are
  /// scripted from one place.
  Dio clientWith(
    FakeAdapter adapter,
    TokenStorage storage, {
    SessionEndedCallback? onSessionExpired,
    UpgradeRequiredCallback? onUpgradeRequired,
    String? deviceId,
  }) {
    final dio = Dio(BaseOptions(baseUrl: config.apiRoot))
      ..httpClientAdapter = adapter;
    final refreshDio = Dio(BaseOptions(baseUrl: config.apiRoot))
      ..httpClientAdapter = adapter;

    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        storage: storage,
        config: config,
        refreshClient: refreshDio,
        onSessionExpired: onSessionExpired,
        onUpgradeRequired: onUpgradeRequired,
        deviceId: deviceId,
      ),
    );
    return dio;
  }

  test('attaches the bearer token, but not to the login call', () async {
    final storage = FakeTokenStorage(access: 'token-1', refresh: 'r-1');
    final adapter = FakeAdapter((_) => json({'ok': true}, 200));

    final api = ApiClient(config: config, storage: storage);
    api.dio.httpClientAdapter = adapter;

    await api.dio.get<dynamic>(ApiEndpoints.me);
    await api.dio.post<dynamic>(ApiEndpoints.login, data: {'email': 'a@b.c'});

    expect(
      adapter.requests[0].headers[AppConstants.authorizationHeader],
      'Bearer token-1',
    );
    expect(
      adapter.requests[1].headers.containsKey(AppConstants.authorizationHeader),
      isFalse,
    );
  });

  test(
    'version and platform ride on every request, refresh included',
    () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
      final adapter = FakeAdapter((options) {
        if (options.path == ApiEndpoints.refresh) {
          return json({
            'access_token': 'fresh',
            'refresh_token': 'r-2',
            'token_type': 'Bearer',
            'expires_in': 900,
          }, 200);
        }
        final auth = options.headers[AppConstants.authorizationHeader];
        return auth == 'Bearer fresh'
            ? json({'id': 'u1'}, 200)
            : json({'message': 'Unauthorized'}, 401);
      });

      final api = ApiClient(
        config: config,
        storage: storage,
        device: const DeviceIdentity(
          deviceId: 'device-id-123',
          platform: 'macos',
          appVersion: '1.2.3+45',
        ),
      );
      api.dio.httpClientAdapter = adapter;
      // The interceptor builds its own refresh Dio; point that one at the fake too.
      final interceptor = api.dio.interceptors
          .whereType<AuthInterceptor>()
          .single;
      // ignore: invalid_use_of_visible_for_testing_member
      interceptor.refreshClientForTest.httpClientAdapter = adapter;

      await api.dio.get<dynamic>(ApiEndpoints.me);

      // original, refresh, replay
      expect(adapter.requests.map((r) => r.path), [
        ApiEndpoints.me,
        ApiEndpoints.refresh,
        ApiEndpoints.me,
      ]);
      for (final request in adapter.requests) {
        expect(
          request.headers['X-App-Version'],
          '1.2.3+45',
          reason: request.path,
        );
        expect(
          request.headers['X-App-Platform'],
          'macos',
          reason: request.path,
        );
      }
    },
  );

  test('without a device identity no version headers are sent', () async {
    final api = ApiClient(config: config, storage: FakeTokenStorage());
    final adapter = FakeAdapter((_) => json({'ok': true}, 200));
    api.dio.httpClientAdapter = adapter;

    await api.dio.get<dynamic>(ApiEndpoints.me);

    expect(
      adapter.requests.single.headers.containsKey('X-App-Version'),
      isFalse,
    );
  });

  test('401 refreshes the token and replays the request', () async {
    final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
    var refreshCalls = 0;

    final adapter = FakeAdapter((options) {
      if (options.path == ApiEndpoints.refresh) {
        refreshCalls++;
        return json({
          'access_token': 'fresh',
          'refresh_token': 'r-2',
          'token_type': 'Bearer',
          'expires_in': 900,
        }, 200);
      }
      // /me only accepts the refreshed token.
      final auth = options.headers[AppConstants.authorizationHeader];
      return auth == 'Bearer fresh'
          ? json({'id': 'u1', 'email': 'anna@bookslane.com'}, 200)
          : json({'message': 'Unauthorized'}, 401);
    });

    final dio = clientWith(adapter, storage);

    final response = await dio.get<dynamic>(ApiEndpoints.me);

    expect(response.statusCode, 200);
    expect(response.data['email'], 'anna@bookslane.com');
    expect(refreshCalls, 1);
    expect(storage.access, 'fresh'); // new pair persisted
    expect(storage.refresh, 'r-2');
  });

  test(
    'a failed refresh clears tokens and reports the expired session',
    () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'dead');
      var expired = false;

      final adapter = FakeAdapter((options) {
        return options.path == ApiEndpoints.refresh
            ? json({'message': 'Invalid refresh token'}, 401)
            : json({'message': 'Unauthorized'}, 401);
      });

      final dio = clientWith(
        adapter,
        storage,
        onSessionExpired: (_) => expired = true,
      );

      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );

      expect(expired, isTrue);
      expect(storage.clearCount, 1);
      expect(storage.access, isNull);
    },
  );

  group('the API says the session is over', () {
    for (final code in AuthErrorCode.sessionEnding) {
      test(
        '$code: no refresh is tried; tokens cleared; the reason is passed on',
        () async {
          final storage = FakeTokenStorage(access: 'a', refresh: 'r');
          String? reason;
          var refreshCalls = 0;
          final adapter = FakeAdapter((options) {
            if (options.path == ApiEndpoints.refresh) refreshCalls++;
            return json({
              'statusCode': 401,
              'message': 'x',
              'errorCode': code,
            }, 401);
          });
          final dio = clientWith(
            adapter,
            storage,
            onSessionExpired: (c) => reason = c,
          );

          await expectLater(
            dio.get<dynamic>(ApiEndpoints.me),
            throwsA(isA<DioException>()),
          );

          expect(refreshCalls, 0);
          expect(reason, code);
          expect(storage.access, isNull);
          expect(storage.refresh, isNull);
        },
      );
    }

    test('a refresh refused as REFRESH_REUSED reports that reason', () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'copied');
      String? reason;
      final adapter = FakeAdapter(
        (options) => options.path == ApiEndpoints.refresh
            ? json({
                'statusCode': 401,
                'message': 'x',
                'errorCode': AuthErrorCode.refreshReused,
              }, 401)
            : json({'message': 'Unauthorized'}, 401),
      );
      final dio = clientWith(
        adapter,
        storage,
        onSessionExpired: (c) => reason = c,
      );

      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );

      expect(reason, AuthErrorCode.refreshReused);
      expect(storage.refresh, isNull);
    });

    test(
      'a refresh refused with no code still ends the session (reason null)',
      () async {
        final storage = FakeTokenStorage(access: 'stale', refresh: 'dead');
        var fired = false;
        String? reason = 'unset';
        final adapter = FakeAdapter(
          (options) => json({'message': 'Unauthorized'}, 401),
        );
        final dio = clientWith(
          adapter,
          storage,
          onSessionExpired: (c) {
            fired = true;
            reason = c;
          },
        );

        await expectLater(
          dio.get<dynamic>(ApiEndpoints.me),
          throwsA(isA<DioException>()),
        );

        expect(fired, isTrue);
        expect(reason, isNull);
      },
    );
  });

  group('a refresh that could not be completed does not sign anyone out', () {
    test('offline during the refresh', () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
      var expired = false;
      final adapter = FakeAdapter((options) {
        if (options.path == ApiEndpoints.refresh) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return json({'message': 'Unauthorized'}, 401);
      });
      final dio = clientWith(
        adapter,
        storage,
        onSessionExpired: (_) => expired = true,
      );

      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );

      expect(expired, isFalse);
      expect(storage.access, 'stale');
      expect(
        storage.refresh,
        'r-1',
        reason: 'the refresh token must survive a blip',
      );
      expect(storage.clearCount, 0);
    });

    test('server error (500) during the refresh', () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
      var expired = false;
      final adapter = FakeAdapter(
        (options) => options.path == ApiEndpoints.refresh
            ? json({'message': 'boom'}, 500)
            : json({'message': 'Unauthorized'}, 401),
      );
      final dio = clientWith(
        adapter,
        storage,
        onSessionExpired: (_) => expired = true,
      );

      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );

      expect(expired, isFalse);
      expect(storage.refresh, 'r-1');
    });

    test(
      'the next request can still refresh once the network is back',
      () async {
        final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
        var online = false;
        final adapter = FakeAdapter((options) {
          if (options.path == ApiEndpoints.refresh) {
            if (!online) {
              throw DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              );
            }
            return json({'access_token': 'fresh', 'refresh_token': 'r-2'}, 200);
          }
          return options.headers[AppConstants.authorizationHeader] ==
                  'Bearer fresh'
              ? json({'ok': true}, 200)
              : json({'message': 'Unauthorized'}, 401);
        });
        final dio = clientWith(adapter, storage);

        await expectLater(
          dio.get<dynamic>(ApiEndpoints.me),
          throwsA(isA<DioException>()),
        );
        online = true;
        final response = await dio.get<dynamic>(ApiEndpoints.me);

        expect(response.statusCode, 200);
        expect(storage.refresh, 'r-2');
      },
    );
  });

  group('rotation', () {
    test(
      'each refresh sends the latest refresh token and the device id',
      () async {
        final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
        final sentRefresh = <Map>[];
        var generation = 1;
        final adapter = FakeAdapter((options) {
          if (options.path == ApiEndpoints.refresh) {
            sentRefresh.add(Map<String, dynamic>.from(options.data as Map));
            generation++;
            return json({
              'access_token': 'access-$generation',
              'refresh_token': 'r-$generation',
            }, 200);
          }
          final auth = options.headers[AppConstants.authorizationHeader];
          return auth == 'Bearer access-$generation'
              ? json({'ok': true}, 200)
              : json({'message': 'Unauthorized'}, 401);
        });
        final dio = clientWith(adapter, storage, deviceId: 'device-id-123');

        await dio.get<dynamic>(ApiEndpoints.me); // stale -> refresh 1
        generation++; // the server rotates the access token again later
        await dio.get<dynamic>(ApiEndpoints.me); // 401 -> refresh 2

        expect(sentRefresh[0], {
          'refresh_token': 'r-1',
          'device_id': 'device-id-123',
        });
        expect(
          sentRefresh[1]['refresh_token'],
          'r-2',
          reason: 'must use the ROTATED token',
        );
        expect(storage.refresh, isNot('r-1'));
      },
    );

    test('no device id is invented when the install has none', () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
      Map? sent;
      final adapter = FakeAdapter((options) {
        if (options.path == ApiEndpoints.refresh) {
          sent = Map<String, dynamic>.from(options.data as Map);
          return json({'access_token': 'fresh', 'refresh_token': 'r-2'}, 200);
        }
        return options.headers[AppConstants.authorizationHeader] ==
                'Bearer fresh'
            ? json({'ok': true}, 200)
            : json({'message': 'Unauthorized'}, 401);
      });
      await clientWith(adapter, storage).get<dynamic>(ApiEndpoints.me);

      expect(sent, {'refresh_token': 'r-1'});
    });
  });

  group('requests that must not be mistaken for an expired token', () {
    test(
      '426 UPGRADE_REQUIRED passes through: no refresh, nobody signed out',
      () async {
        final storage = FakeTokenStorage(access: 'a', refresh: 'r');
        var expired = false;
        var refreshCalls = 0;
        final adapter = FakeAdapter((options) {
          if (options.path == ApiEndpoints.refresh) refreshCalls++;
          return json({
            'statusCode': 426,
            'message': 'update',
            'errorCode': AuthErrorCode.upgradeRequired,
            'min_version': '1.2.0',
          }, 426);
        });
        final dio = clientWith(
          adapter,
          storage,
          onSessionExpired: (_) => expired = true,
        );

        final error = await dio
            .get<dynamic>(ApiEndpoints.me)
            .then<DioException?>((_) => null)
            .catchError((Object e) => e as DioException);

        expect(error?.response?.statusCode, 426);
        expect(refreshCalls, 0);
        expect(expired, isFalse);
        expect(storage.refresh, 'r');
      },
    );

    test('a request flagged skipRefresh never refreshes on 401', () async {
      final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
      var refreshCalls = 0;
      final adapter = FakeAdapter((options) {
        if (options.path == ApiEndpoints.refresh) refreshCalls++;
        return json({'message': 'Unauthorized'}, 401);
      });
      final dio = clientWith(adapter, storage);

      await expectLater(
        dio.post<dynamic>(
          ApiEndpoints.logout,
          options: Options(extra: {AuthInterceptor.skipRefreshFlag: true}),
        ),
        throwsA(isA<DioException>()),
      );

      expect(refreshCalls, 0);
      expect(storage.refresh, 'r-1');
    });
  });

  group('426 UPGRADE_REQUIRED is reported, from any request', () {
    ResponseBody upgrade() => json({
      'statusCode': 426,
      'message': 'update',
      'errorCode': AuthErrorCode.upgradeRequired,
      'min_version': '1.2.0',
    }, 426);

    test('on an ordinary request, with the minimum version', () async {
      final storage = FakeTokenStorage(access: 'a', refresh: 'r');
      final reported = <String?>[];
      final dio = clientWith(
        FakeAdapter((_) => upgrade()),
        storage,
        onUpgradeRequired: reported.add,
      );

      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );

      expect(reported, ['1.2.0']);
      expect(storage.refresh, 'r');
    });

    test('on the login call itself (an old build never gets in)', () async {
      final reported = <String?>[];
      final dio = clientWith(
        FakeAdapter((_) => upgrade()),
        FakeTokenStorage(),
        onUpgradeRequired: reported.add,
      );

      await expectLater(
        dio.post<dynamic>(ApiEndpoints.login, data: {'email': 'a@b.c'}),
        throwsA(isA<DioException>()),
      );

      expect(reported, ['1.2.0']);
    });

    test(
      'during a refresh: reported, and the user is NOT signed out',
      () async {
        final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
        final reported = <String?>[];
        var expired = false;
        final adapter = FakeAdapter(
          (options) => options.path == ApiEndpoints.refresh
              ? upgrade()
              : json({'message': 'Unauthorized'}, 401),
        );
        final dio = clientWith(
          adapter,
          storage,
          onUpgradeRequired: reported.add,
          onSessionExpired: (_) => expired = true,
        );

        await expectLater(
          dio.get<dynamic>(ApiEndpoints.me),
          throwsA(isA<DioException>()),
        );

        expect(reported, ['1.2.0']);
        expect(expired, isFalse);
        expect(storage.refresh, 'r-1');
      },
    );

    test('a 426 with no minimum still reports', () async {
      final reported = <String?>[];
      final dio = clientWith(
        FakeAdapter((_) => json({'statusCode': 426, 'message': 'update'}, 426)),
        FakeTokenStorage(),
        onUpgradeRequired: reported.add,
      );
      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );
      expect(reported, [null]);
    });

    test('other errors never report an upgrade', () async {
      final reported = <String?>[];
      final dio = clientWith(
        FakeAdapter((_) => json({'message': 'boom'}, 500)),
        FakeTokenStorage(),
        onUpgradeRequired: reported.add,
      );
      await expectLater(
        dio.get<dynamic>(ApiEndpoints.me),
        throwsA(isA<DioException>()),
      );
      expect(reported, isEmpty);
    });
  });

  test('concurrent 401s trigger exactly one refresh', () async {
    final storage = FakeTokenStorage(access: 'stale', refresh: 'r-1');
    var refreshCalls = 0;

    final adapter = FakeAdapter((options) {
      if (options.path == ApiEndpoints.refresh) {
        refreshCalls++;
        return json({'access_token': 'fresh', 'refresh_token': 'r-2'}, 200);
      }
      final auth = options.headers[AppConstants.authorizationHeader];
      return auth == 'Bearer fresh'
          ? json({'ok': true}, 200)
          : json({'message': 'Unauthorized'}, 401);
    });

    final dio = clientWith(adapter, storage);

    final responses = await Future.wait([
      dio.get<dynamic>(ApiEndpoints.me),
      dio.get<dynamic>('/books'),
      dio.get<dynamic>('/orders'),
    ]);

    expect(responses.every((r) => r.statusCode == 200), isTrue);
    expect(refreshCalls, 1, reason: 'parallel 401s must share one refresh');
  });
}
