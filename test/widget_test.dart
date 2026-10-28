import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_scoket/core/network/api_client.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/auth_session_guard.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/auth_wrapper.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/controllers/auth_controller.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/service/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('unauthenticated startup shows email login without Google OAuth',
      (tester) async {
    final api =
        ApiClient(client: MockClient((_) async => http.Response('{}', 500)));
    final auth = AuthController(service: AuthService(api: api));
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: const MaterialApp(home: AuthWrapper()),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await auth.initializeAuth();
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sign out dismisses protected routes and returns to root login',
      (tester) async {
    final api = ApiClient(client: MockClient((request) async {
      return http.Response(
          jsonEncode(request.url.path == '/api/users/me'
              ? {'id': 'user-1', 'email': 'mentor@example.com'}
              : {'access_token': 'access', 'refresh_token': 'refresh'}),
          200);
    }));
    final auth = AuthController(service: AuthService(api: api));
    addTearDown(auth.dispose);
    addTearDown(api.dispose);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        navigatorKey: key,
        builder: (_, child) =>
            AuthSessionGuard(navigatorKey: key, child: child!),
        home: Consumer<AuthController>(
            builder: (_, auth, __) => Scaffold(
                  body: Text(auth.isAuthenticated ? 'Home' : 'Login'),
                )),
      ),
    ));
    await auth.signIn(email: 'mentor@example.com', password: 'password');
    await tester.pumpAndSettle();
    key.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Private report'))));
    await tester.pumpAndSettle();
    expect(find.text('Private report'), findsOneWidget);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.text('Private report'), findsNothing);
    expect(find.text('Login'), findsOneWidget);
    expect(key.currentState!.canPop(), false);
    await tester.pumpWidget(const SizedBox());
  });
}
