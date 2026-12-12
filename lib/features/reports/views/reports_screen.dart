import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/models/transaction_model.dart';

import '../../transactions/viewmodels/transaction_provider.dart';

final reportsProvider = Provider<AsyncValue<List<TransactionModel>>>((ref) {
  return ref.watch(transactionsProvider);
});

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTime selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    selectedMonth = DateTime(now.year, now.month);
  }

  void changeMonth(int difference) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year,
        selectedMonth.month + difference,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(reportsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Financial Reports')),
      body: transactionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) =>
            Center(child: Text('Could not load reports: $error')),
        data: (transactions) {
          final monthlyTransactions = transactions.where((transaction) {
            return transaction.date.year == selectedMonth.year &&
                transaction.date.month == selectedMonth.month;
          }).toList();

          final income = monthlyTransactions
              .where((transaction) => transaction.type == 'income')
              .fold<double>(0, (sum, item) => sum + item.amount);

          final expenses = monthlyTransactions
              .where((transaction) => transaction.type == 'expense')
              .fold<double>(0, (sum, item) => sum + item.amount);

          final savings = income - expenses;

          final categoryTotals = <String, double>{};

          for (final transaction in monthlyTransactions) {
            if (transaction.type == 'expense') {
              categoryTotals.update(
                transaction.category,
                (value) => value + transaction.amount,
                ifAbsent: () => transaction.amount,
              );
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Month selector
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    DateFormat('MMMM yyyy').format(selectedMonth),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  IconButton(
                    onPressed: () => changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Summary cards
              Row(
                children: [
                  Expanded(
                    child: _summaryCard(
                      'Income',
                      income,
                      Colors.green,
                      Icons.trending_up,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _summaryCard(
                      'Expenses',
                      expenses,
                      Colors.red,
                      Icons.trending_down,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              _summaryCard(
                'Net Savings',
                savings,
                savings >= 0 ? Colors.green : Colors.red,
                Icons.account_balance_wallet_outlined,
              ),

              const SizedBox(height: 24),

              const Text(
                'Expense Breakdown',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              if (categoryTotals.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('No expense data for this month.'),
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: categoryTotals.entries.map((entry) {
                        final percentage = expenses > 0
                            ? entry.value / expenses
                            : 0.0;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text(entry.key)),
                                  Text('LKR ${entry.value.toStringAsFixed(2)}'),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LinearProgressIndicator(
                                value: percentage.clamp(0.0, 1.0),
                                minHeight: 8,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${(percentage * 100).toStringAsFixed(1)}%',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

              const SizedBox(height: 24),

              const Text(
                'Recent Monthly Transactions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              if (monthlyTransactions.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: Text('No transactions this month.')),
                  ),
                )
              else
                ...monthlyTransactions.reversed.take(10).map((transaction) {
                  final isIncome = transaction.type == 'income';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Icon(
                          isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                          color: isIncome ? Colors.green : Colors.red,
                        ),
                      ),
                      title: Text(transaction.title),
                      subtitle: Text(
                        '${transaction.category} • '
                        '${DateFormat('dd MMM yyyy').format(transaction.date)}',
                      ),
                      trailing: Text(
                        '${isIncome ? '+' : '-'} LKR '
                        '${transaction.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          color: isIncome ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }

  Widget _summaryCard(String title, double amount, Color color, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 6),
            Text(
              'LKR ${amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
