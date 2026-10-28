import 'package:flutter/foundation.dart';
import 'package:web_scoket/core/network/api_client.dart';
import '../models/app_user.dart';
import '../service/auth_service.dart';

enum AuthState { initial, loading, authenticated, unauthenticated, error }

class AuthController extends ChangeNotifier {
  AuthController({AuthService? service}) : _service = service ?? AuthService() {
    _service.api.addListener(_onSessionChanged);
  }

  final AuthService _service;
  AuthState _authState = AuthState.initial;
  String? _errorMessage;
  AppUser? _currentUser;
  bool _isPasswordVisible = false;
  bool _isSignupLoading = false;
  bool _isSigninLoading = false;
  bool _disposed = false;
  Future<void>? _initialization;

  AuthState get authState => _authState;
  String? get errorMessage => _errorMessage;
  AppUser? get currentUser => _currentUser;
  bool get isPasswordVisible => _isPasswordVisible;
  bool get isSignupLoading => _isSignupLoading;
  bool get isSigninLoading => _isSigninLoading;
  bool get isGoogleSigninLoading => false;
  bool get isResetPasswordLoading => false;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading =>
      _isSignupLoading || _isSigninLoading || _authState == AuthState.loading;

  Future<void> initializeAuth() => _initialization ??= _restore();

  Future<void> _restore() async {
    try {
      _currentUser = await _service.restoreSession();
      _authState =
          isAuthenticated ? AuthState.authenticated : AuthState.unauthenticated;
    } catch (e) {
      _currentUser = null;
      _authState = AuthState.unauthenticated;
      _errorMessage = _message(e);
    }
    _notify();
  }

  void _onSessionChanged() {
    if (!_service.api.hasSession) {
      _currentUser = null;
      _authState = AuthState.unauthenticated;
      _notify();
    }
  }

  void setPasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    _notify();
  }

  Future<bool> signUp(
      {required String email,
      required String password,
      required String fullName}) async {
    _isSignupLoading = true;
    _errorMessage = null;
    _notify();
    try {
      _currentUser = await _service.signUp(
          email: email, password: password, fullName: fullName);
      _authState = AuthState.authenticated;
      return true;
    } catch (e) {
      _setError(_message(e));
      return false;
    } finally {
      _isSignupLoading = false;
      _notify();
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    _isSigninLoading = true;
    _errorMessage = null;
    _notify();
    try {
      _currentUser = await _service.signIn(email: email, password: password);
      _authState = AuthState.authenticated;
      return true;
    } catch (e) {
      _setError(_message(e));
      return false;
    } finally {
      _isSigninLoading = false;
      _notify();
    }
  }

  Future<bool> signOut() async {
    try {
      await _service.signOut();
      _currentUser = null;
      _authState = AuthState.unauthenticated;
      _errorMessage = null;
      _notify();
      return true;
    } catch (e) {
      _setError(_message(e));
      return false;
    }
  }

  // The supplied Next.js app exposes neither OAuth nor password recovery.
  // Keep these guards for existing screens without calling the old provider.
  Future<bool> signInWithGoogle() async {
    _setError(
        'Google sign-in is currently unavailable. Please use email and password.');
    return false;
  }

  Future<bool> resetPassword({required String email}) async {
    _setError(
        'Password reset is currently unavailable. Please contact your administrator.');
    return false;
  }

  Future<bool> verifyAndResetPassword(
          {required String email,
          required String otp,
          required String newPassword}) =>
      resetPassword(email: email);

  void _setError(String message) {
    _errorMessage = message;
    _authState = AuthState.error;
    _notify();
  }

  String _message(Object error) => error is ApiException
      ? error.message
      : 'Unable to complete the request. Please try again.';

  void clearError() {
    _errorMessage = null;
    _authState =
        isAuthenticated ? AuthState.authenticated : AuthState.unauthenticated;
    _notify();
  }

  String? get userDisplayName =>
      _currentUser?.fullName ?? _currentUser?.email.split('@').first;
  String? get userAvatarUrl => _currentUser?.avatarUrl;
  bool get isGoogleUser => false;

  Future<Map<String, dynamic>?> getUserProfile() async {
    if (!isAuthenticated) return null;
    try {
      return await _service.getUserProfile();
    } catch (e) {
      _setError(_message(e));
      return null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _service.api.removeListener(_onSessionChanged);
    super.dispose();
  }
}
