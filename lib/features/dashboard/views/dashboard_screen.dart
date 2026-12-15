import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../transactions/viewmodels/transaction_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const Color primary = Color(0xFF3157D5);
  static const Color background = Color(0xFFF5F7FB);
  static const Color incomeColor = Color(0xFF159B70);
  static const Color expenseColor = Color(0xFFE35D6A);

  String _formatAmount(double amount) {
    return 'LKR ${amount.toStringAsFixed(2)}';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();

    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return 'Today';
    }

    final yesterday = now.subtract(const Duration(days: 1));

    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }

    return '${date.day}/${date.month}/${date.year}';
  }

  IconData _categoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'food':
        return Icons.restaurant;
      case 'transport':
        return Icons.directions_bus_outlined;
      case 'shopping':
        return Icons.shopping_bag_outlined;
      case 'salary':
        return Icons.account_balance_wallet_outlined;
      case 'bills':
        return Icons.receipt_long_outlined;
      case 'entertainment':
        return Icons.movie_outlined;
      case 'health':
        return Icons.medical_services_outlined;
      default:
        return Icons.receipt_long_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: transactionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Unable to load dashboard: $error'),
            ),
          ),
          data: (transactions) {
            final income = transactions
                .where((t) => t.type == 'income')
                .fold<double>(0, (sum, t) => sum + t.amount);

            final expenses = transactions
                .where((t) => t.type == 'expense')
                .fold<double>(0, (sum, t) => sum + t.amount);

            final balance = income - expenses;

            final now = DateTime.now();

            final monthlyExpenses = transactions
                .where(
                  (t) =>
                      t.type == 'expense' &&
                      t.date.year == now.year &&
                      t.date.month == now.month,
                )
                .fold<double>(0, (sum, t) => sum + t.amount);

            final recentTransactions = transactions.take(3).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context),
                  const SizedBox(height: 28),

                  _buildBalanceCard(balance),
                  const SizedBox(height: 20),

                  _buildFinancialSummary(income, expenses),
                  const SizedBox(height: 28),

                  _buildSectionHeader('Monthly Overview'),
                  const SizedBox(height: 14),

                  _buildMonthlyOverview(monthlyExpenses),
                  const SizedBox(height: 28),

                  _buildSectionHeader('Recent Transactions'),
                  const SizedBox(height: 14),

                  if (recentTransactions.isEmpty)
                    _buildEmptyTransactions()
                  else
                    ...recentTransactions.map(
                      (transaction) => TransactionItem(
                        title: transaction.title,
                        category: transaction.category,
                        date: _formatDate(transaction.date),
                        amount:
                            '${transaction.type == 'income' ? '+' : '-'} ${_formatAmount(transaction.amount)}',
                        icon: _categoryIcon(transaction.category),
                        isIncome: transaction.type == 'income',
                      ),
                    ),

                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        context.push('/transactions');
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('View All Transactions'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(color: primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // Dashboard header
  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back,',
                style: TextStyle(fontSize: 14, color: Color(0xFF7B8497)),
              ),
              SizedBox(height: 4),
              Text(
                'Your Finances',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF18233B),
                ),
              ),
            ],
          ),
        ),

        // Notification icon
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: IconButton(
            tooltip: 'Notifications',
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFF18233B),
              size: 25,
            ),
            onPressed: () {
              // Notification functionality can be added later.
            },
          ),
        ),

        const SizedBox(width: 10),

        // Profile icon
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: IconButton(
            tooltip: 'My Profile',
            icon: const Icon(
              Icons.person_outline_rounded,
              color: Color(0xFF18233B),
              size: 25,
            ),
            onPressed: () {
              context.push('/profile');
            },
          ),
        ),
      ],
    );
  }

  // Balance card
  Widget _buildBalanceCard(double balance) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3157D5), Color(0xFF5278ED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total Balance',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(
            _formatAmount(balance),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(35),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Income minus expenses',
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // Income and expense summary
  Widget _buildFinancialSummary(double income, double expenses) {
    return Row(
      children: [
        Expanded(
          child: SummaryCard(
            title: 'Income',
            amount: _formatAmount(income),
            icon: Icons.arrow_downward_rounded,
            color: incomeColor,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SummaryCard(
            title: 'Expenses',
            amount: _formatAmount(expenses),
            icon: Icons.arrow_upward_rounded,
            color: expenseColor,
          ),
        ),
      ],
    );
  }

  // Section heading
  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Color(0xFF18233B),
      ),
    );
  }

  // Monthly overview
  Widget _buildMonthlyOverview(double monthlyExpenses) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly spending',
            style: TextStyle(fontSize: 14, color: Color(0xFF7B8497)),
          ),
          const SizedBox(height: 12),
          Text(
            _formatAmount(monthlyExpenses),
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Total expenses recorded this month',
            style: TextStyle(fontSize: 12, color: Color(0xFF7B8497)),
          ),
        ],
      ),
    );
  }

  // Empty transactions message
  Widget _buildEmptyTransactions() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Icon(Icons.receipt_long_outlined, size: 40, color: Color(0xFF8992A5)),
          SizedBox(height: 10),
          Text(
            'No transactions yet',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF18233B),
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Your recent transactions will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF8992A5)),
          ),
        ],
      ),
    );
  }
}

// Summary card component
class SummaryCard extends StatelessWidget {
  final String title;
  final String amount;
  final IconData icon;
  final Color color;

  const SummaryCard({
    super.key,
    required this.title,
    required this.amount,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 13, color: Color(0xFF7B8497)),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF18233B),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Recent transaction item component
class TransactionItem extends StatelessWidget {
  final String title;
  final String category;
  final String date;
  final String amount;
  final IconData icon;
  final bool isIncome;

  const TransactionItem({
    super.key,
    required this.title,
    required this.category,
    required this.date,
    required this.amount,
    required this.icon,
    required this.isIncome,
  });

  @override
  Widget build(BuildContext context) {
    final color = isIncome
        ? DashboardScreen.incomeColor
        : DashboardScreen.expenseColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$category • $date',
                  style: const TextStyle(
                    color: Color(0xFF8992A5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
