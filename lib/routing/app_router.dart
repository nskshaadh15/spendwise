import 'package:go_router/go_router.dart';

import '../features/dashboard/views/dashboard_screen.dart';
import '../features/transactions/views/transactions_screen.dart';
import '../features/transactions/views/add_transaction_screen.dart';
import '../data/models/transaction_model.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
    GoRoute(
      path: '/transactions',
      builder: (context, state) => const TransactionsScreen(),
    ),
    GoRoute(
      path: '/add-transaction',
      builder: (context, state) =>
          AddTransactionScreen(transaction: state.extra as TransactionModel?),
    ),
  ],
);
