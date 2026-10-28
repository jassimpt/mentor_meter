import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'controllers/auth_controller.dart';

/// Dismiss protected routes when signing out or when token refresh expires.
class AuthSessionGuard extends StatefulWidget {
  const AuthSessionGuard(
      {super.key, required this.navigatorKey, required this.child});
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AuthSessionGuard> createState() => _AuthSessionGuardState();
}

class _AuthSessionGuardState extends State<AuthSessionGuard> {
  AuthController? _auth;
  bool _wasAuthenticated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthController>();
    if (identical(auth, _auth)) return;
    _auth?.removeListener(_onAuthChanged);
    _auth = auth;
    _wasAuthenticated = auth.isAuthenticated;
    auth.addListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    final authenticated = _auth!.isAuthenticated;
    if (_wasAuthenticated && !authenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_auth!.isAuthenticated) {
          widget.navigatorKey.currentState?.popUntil((route) => route.isFirst);
        }
      });
    }
    _wasAuthenticated = authenticated;
  }

  @override
  Widget build(BuildContext context) => widget.child;

  @override
  void dispose() {
    _auth?.removeListener(_onAuthChanged);
    super.dispose();
  }
}
