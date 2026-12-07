import 'package:go_router/go_router.dart';

import '../features/dashboard/views/dashboard_screen.dart';
import '../features/transactions/views/transactions_screen.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const DashboardScreen()),
    GoRoute(
      path: '/transactions',
      builder: (context, state) => const TransactionsScreen(),
    ),
  ],
);
