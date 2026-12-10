import 'package:go_router/go_router.dart';

import '../data/models/transaction_model.dart';
import '../features/dashboard/views/dashboard_screen.dart';
import '../features/transactions/views/transactions_screen.dart';
import '../features/transactions/views/add_transaction_screen.dart';
import '../features/budgets/views/budgets_screen.dart';
import '../features/categories/views/categories_screen.dart';
import 'main_navigation_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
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
      ],
    ),

    // Keep the transaction form outside the bottom navigation.
    GoRoute(
      path: '/add-transaction',
      builder: (context, state) =>
          AddTransactionScreen(transaction: state.extra as TransactionModel?),
    ),
  ],
);
