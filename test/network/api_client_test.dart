import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_scoket/core/network/api_client.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/service/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Map<String, dynamic> tokens(String prefix) => {
        'access_token': '$prefix-access',
        'refresh_token': '$prefix-refresh',
      };
  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  test('registration and login use public routes then load the API user',
      () async {
    final requests = <http.Request>[];
    final api = ApiClient(client: MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/users/me') {
        expect(request.headers['Authorization'], 'Bearer new-access');
        return json({
          'id': 'user-1',
          'email': 'mentor@example.com',
          'full_name': 'Mentor'
        });
      }
      expect(request.headers.containsKey('Authorization'), false);
      return json(tokens('new'));
    }));
    addTearDown(api.dispose);
    final auth = AuthService(api: api);
    final user = await auth.signUp(
        email: 'mentor@example.com', password: 'secret', fullName: 'Mentor');
    expect(user.id, 'user-1');
    expect(requests.first.url.toString(),
        'https://www.mentormeter.online/api/auth/register');
    expect(jsonDecode(requests.first.body), {
      'email': 'mentor@example.com',
      'password': 'secret',
      'full_name': 'Mentor',
    });
    await auth.signIn(email: 'mentor@example.com', password: 'secret');
    expect(requests[2].url.path, '/api/auth/login');
    expect(jsonDecode(requests[2].body),
        {'email': 'mentor@example.com', 'password': 'secret'});
  });

  test('saved Next.js session survives a client restart', () async {
    final first = ApiClient(client: MockClient((_) async => json({})));
    await first.setSession(tokens('saved'));
    first.dispose();
    final api = ApiClient(client: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer saved-access');
      return json([]);
    }));
    addTearDown(api.dispose);
    await api.get('/api/reviews');
    expect(api.hasSession, true);
    await api.clearSession();
    expect(
        (await SharedPreferences.getInstance()).getString(ApiClient.sessionKey),
        isNull);
  });

  test('401 refresh rotates tokens and retries exactly once', () async {
    var protectedCalls = 0;
    final api = ApiClient(client: MockClient((request) async {
      if (request.url.path == '/api/auth/refresh') {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'refresh_token': 'old-refresh'});
        expect(request.headers.containsKey('Authorization'), false);
        return json(tokens('new'));
      }
      protectedCalls++;
      if (protectedCalls == 1) return json({'detail': 'Unauthorized'}, 401);
      expect(request.headers['Authorization'], 'Bearer new-access');
      return json([]);
    }));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    expect(await api.get('/api/reviews'), []);
    expect(protectedCalls, 2);
  });

  test('concurrent unauthorized requests share one refresh', () async {
    var refreshes = 0;
    final api = ApiClient(client: MockClient((request) async {
      if (request.url.path == '/api/auth/refresh') {
        refreshes++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return json(tokens('new'));
      }
      if (request.headers['Authorization'] == 'Bearer old-access') {
        return json({'detail': 'Unauthorized'}, 401);
      }
      return json([]);
    }));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    await Future.wait([api.get('/api/reviews'), api.get('/api/schedules')]);
    expect(refreshes, 1);
  });

  test('rejected refresh clears session and notifies listeners', () async {
    final api = ApiClient(
        client: MockClient((_) async => json({'detail': 'Unauthorized'}, 401)));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    var notified = false;
    api.addListener(() => notified = true);
    await expectLater(api.get('/api/reviews'), throwsA(isA<ApiException>()));
    expect(api.hasSession, false);
    expect(notified, true);
  });

  test('temporary refresh failure preserves session for a retry', () async {
    final api = ApiClient(
        client: MockClient((request) async =>
            request.url.path == '/api/auth/refresh'
                ? json({'detail': 'Temporarily unavailable'}, 503)
                : json({'detail': 'Unauthorized'}, 401)));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    await expectLater(
        api.get('/api/reviews'),
        throwsA(isA<ApiException>()
            .having((error) => error.statusCode, 'status', 503)));
    expect(api.hasSession, true);
  });

  test('public login rejection does not try refreshing old credentials',
      () async {
    final api = ApiClient(client: MockClient((request) async {
      expect(request.url.path, '/api/auth/login');
      return json({'detail': 'Invalid email or password'}, 401);
    }));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    await expectLater(
        api.post('/api/auth/login', {}, authenticated: false),
        throwsA(isA<ApiException>().having(
            (error) => error.message, 'message', 'Invalid email or password')));
  });

  test('responses arriving after sign out cannot restore previous account data',
      () async {
    final pending = Completer<http.Response>();
    final started = Completer<void>();
    final api = ApiClient(client: MockClient((_) {
      started.complete();
      return pending.future;
    }));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    final request = api.get('/api/reviews');
    final expectation = expectLater(request, throwsA(isA<ApiException>()));
    await started.future;
    await api.clearSession();
    pending.complete(json([
      {'id': 'private-review'}
    ]));
    await expectation;
    expect(api.hasSession, false);
  });

  test('handles 204, malformed server responses and API detail errors',
      () async {
    final api = ApiClient(client: MockClient((request) async {
      switch (request.url.path) {
        case '/empty':
          return http.Response('', 204);
        case '/html':
          return http.Response('<html>Gateway error</html>', 502);
        default:
          return json({'detail': 'Review not found'}, 404);
      }
    }));
    addTearDown(api.dispose);
    await api.setSession(tokens('old'));
    expect(await api.delete('/empty'), isNull);
    await expectLater(api.get('/html'), throwsA(isA<ApiException>()));
    await expectLater(
        api.get('/missing'),
        throwsA(isA<ApiException>()
            .having((error) => error.message, 'message', 'Review not found')));
  });

  test('invalid persisted session is discarded', () async {
    SharedPreferences.setMockInitialValues({ApiClient.sessionKey: '{invalid'});
    final api = ApiClient(client: MockClient((_) async => json({})));
    addTearDown(api.dispose);
    await api.initialize();
    expect(api.hasSession, false);
    await expectLater(api.get('/api/reviews'), throwsA(isA<ApiException>()));
  });
}
