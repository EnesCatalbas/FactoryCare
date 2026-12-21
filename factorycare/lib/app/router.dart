import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/settings_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/providers/auth_providers.dart';
import 'home_placeholder_screen.dart';

const _publicRoutes = {'/login', '/register', '/forgot-password'};

/// Pure routing decision: returns the location to redirect to, or null to stay.
/// Protected routes open only for [SessionReady]; everything unresolved or
/// failed is parked on the splash screen, and signed-out users see auth pages.
String? sessionRedirect(SessionState session, String location) {
  switch (session) {
    case SessionReady():
      return (location == '/splash' || _publicRoutes.contains(location))
          ? '/dashboard'
          : null;
    case SessionSignedOut():
      return _publicRoutes.contains(location) ? null : '/login';
    case SessionLoading() ||
        SessionProfileMissing() ||
        SessionBlocked() ||
        SessionError():
      return location == '/splash' ? null : '/splash';
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        sessionRedirect(ref.read(sessionProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/dashboard',
        builder: (_, _) => const HomePlaceholderScreen(),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
