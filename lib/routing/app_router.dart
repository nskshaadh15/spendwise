import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/reports/views/reports_screen.dart';
import '../features/auth/views/profile_screen.dart';

import '../data/models/transaction_model.dart';
import '../features/auth/views/login_screen.dart';
import '../features/auth/views/register_screen.dart';
import '../features/dashboard/views/dashboard_screen.dart';
import '../features/transactions/views/transactions_screen.dart';
import '../features/transactions/views/add_transaction_screen.dart';
import '../features/budgets/views/budgets_screen.dart';
import '../features/categories/views/categories_screen.dart';
import 'main_navigation_shell.dart';

// Refresh GoRouter whenever Supabase authentication changes.
class AuthRefreshNotifier extends ChangeNotifier {
  AuthRefreshNotifier() {
    Supabase.instance.client.auth.onAuthStateChange.listen((_) {
      notifyListeners();
    });
  }
}

final _authRefreshNotifier = AuthRefreshNotifier();

final appRouter = GoRouter(
  initialLocation: '/login',
  refreshListenable: _authRefreshNotifier,

  redirect: (context, state) {
    final session = Supabase.instance.client.auth.currentSession;
    final isLoggedIn = session != null;

    final isAuthRoute =
        state.matchedLocation == '/login' ||
        state.matchedLocation == '/register';

    if (!isLoggedIn && !isAuthRoute) {
      return '/login';
    }

    if (isLoggedIn && isAuthRoute) {
      return '/';
    }

    return null;
  },

  routes: [
    // Authentication routes
    GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterScreen(),
    ),

    // Main application routes
    ShellRoute(
      builder: (context, state, child) {
        return MainNavigationShell(child: child);
      },
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const DashboardScreen(),
        ),
        GoRoute(
          path: '/transactions',
          builder: (context, state) => const TransactionsScreen(),
        ),
        GoRoute(
          path: '/budgets',
          builder: (context, state) => const BudgetsScreen(),
        ),
        GoRoute(
          path: '/categories',
          builder: (context, state) => const CategoriesScreen(),
        ),
        GoRoute(
          path: '/reports',
          builder: (context, state) => const ReportsScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileScreen(),
        ),
      ],
    ),

    // Transaction form outside bottom navigation
    GoRoute(
      path: '/add-transaction',
      builder: (context, state) =>
          AddTransactionScreen(transaction: state.extra as TransactionModel?),
    ),
  ],
);
