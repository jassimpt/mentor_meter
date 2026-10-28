import 'package:web_scoket/core/network/api_client.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService({ApiClient? api}) : api = api ?? ApiClient.instance;
  final ApiClient api;

  Future<AppUser?> restoreSession() async {
    await api.initialize();
    if (!api.hasSession) return null;
    return getCurrentUser();
  }

  Future<AppUser> signIn({required String email, required String password}) =>
      _authenticate(
          '/api/auth/login', {'email': email.trim(), 'password': password});

  Future<AppUser> signUp(
          {required String email,
          required String password,
          required String fullName}) =>
      _authenticate('/api/auth/register', {
        'email': email.trim(),
        'password': password,
        'full_name': fullName.trim(),
      });

  Future<AppUser> _authenticate(String path, Map<String, dynamic> body) async {
    final tokens = await api.post(path, body, authenticated: false);
    await api.setSession(Map<String, dynamic>.from(tokens as Map));
    return getCurrentUser();
  }

  Future<Map<String, dynamic>> getUserProfile() async =>
      Map<String, dynamic>.from(await api.get('/api/users/me') as Map);

  Future<AppUser> getCurrentUser() async =>
      AppUser.fromJson(await getUserProfile());

  // Next.js uses stateless JWTs and has no logout route.
  Future<void> signOut() => api.clearSession();
}
