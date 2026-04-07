import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../features/home/presentation/landing_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/home/presentation/imam_home_screen.dart';
import '../features/home/presentation/imam_profile_screen.dart';
import '../features/home/presentation/admin_home_screen.dart';
import '../features/home/presentation/admin_profile_screen.dart';
import '../shared/widgets/main_navigation.dart';
import '../services/auth_service.dart';

class AppRouter {
  static String? _role;

  static void setRole(String role) => _role = role;
  static String? get role => _role;
  static bool get isImam => _role == 'imam';

  static final router = GoRouter(
    initialLocation: '/',
    refreshListenable: GoRouterRefreshStream(
      FirebaseAuth.instance.authStateChanges(),
    ),
    redirect: (context, state) async {
      final user = FirebaseAuth.instance.currentUser;
      final loggedIn = user != null;
      final onAuth =
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register' ||
          state.matchedLocation == '/';

      if (!loggedIn && !onAuth) return '/login';

      // If logged in but role not loaded yet, fetch it
      if (loggedIn && _role == null) {
        _role = await AuthService.getUserRole();
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const LandingScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return MainNavigation(child: child);
        },
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) =>
                isImam ? const ImamHomeScreen() : const AdminHomeScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) =>
                isImam ? const ImamProfileScreen() : const AdminProfileScreen(),
          ),
        ],
      ),
    ],
  );
}

/// Makes GoRouter react to Firebase auth state changes
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    stream.listen((_) => notifyListeners());
  }
}
