import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/budget_model.dart';
import '../../categories/viewmodels/category_provider.dart';
import '../viewmodels/budget_provider.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetsAsync = ref.watch(budgetsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showAddBudgetDialog(context, ref);
        },
        child: const Icon(Icons.add),
      ),
      body: budgetsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) =>
            Center(child: Text('Error loading budgets: $error')),
        data: (budgets) {
          if (budgets.isEmpty) {
            return const Center(
              child: Text(
                'No budgets created yet.\nAdd your monthly spending limits.',
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: budgets.length,
            itemBuilder: (context, index) {
              final budget = budgets[index];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Icon(
                    budget.isOverall
                        ? Icons.account_balance_wallet
                        : Icons.category,
                  ),
                  title: Text(
                    budget.isOverall
                        ? 'Overall Monthly Budget'
                        : budget.category!,
                  ),
                  subtitle: Text(
                    'Limit: LKR ${budget.amount.toStringAsFixed(2)}',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> _showAddBudgetDialog(BuildContext context, WidgetRef ref) async {
  final amountController = TextEditingController();

  String budgetType = 'overall';
  String? selectedCategory;
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;

  await showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final categoriesAsync = ref.watch(categoriesProvider);

          return AlertDialog(
            title: const Text('Add Monthly Budget'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: budgetType,
                    decoration: const InputDecoration(
                      labelText: 'Budget Type',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'overall',
                        child: Text('Overall Budget'),
                      ),
                      DropdownMenuItem(
                        value: 'category',
                        child: Text('Category Budget'),
                      ),
                    ],
                    onChanged: (value) {
                      setDialogState(() {
                        budgetType = value!;
                        selectedCategory = null;
                      });
                    },
                  ),

                  if (budgetType == 'category') ...[
                    const SizedBox(height: 16),
                    categoriesAsync.when(
                      loading: () => const CircularProgressIndicator(),
                      error: (error, stack) =>
                          Text('Error loading categories: $error'),
                      data: (categories) {
                        final expenseCategories = categories
                            .where((category) => category.type == 'expense')
                            .toList();

                        return DropdownButtonFormField<String>(
                          initialValue: selectedCategory,
                          decoration: const InputDecoration(
                            labelText: 'Expense Category',
                            border: OutlineInputBorder(),
                          ),
                          items: expenseCategories.map((category) {
                            return DropdownMenuItem(
                              value: category.name,
                              child: Text(category.name),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setDialogState(() {
                              selectedCategory = value;
                            });
                          },
                        );
                      },
                    ),
                  ],

                  const SizedBox(height: 16),

                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Budget Amount (LKR)',
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 16),

                  DropdownButtonFormField<int>(
                    initialValue: selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Month',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(12, (index) {
                      final month = index + 1;

                      return DropdownMenuItem(
                        value: month,
                        child: Text(
                          DateTime(2024, month).toString().substring(0, 7),
                        ),
                      );
                    }),
                    onChanged: (value) {
                      setDialogState(() {
                        selectedMonth = value!;
                      });
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    initialValue: selectedYear.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Year',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      final year = int.tryParse(value);

                      if (year != null && year >= 2000 && year <= 2100) {
                        selectedYear = year;
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final amount = double.tryParse(amountController.text.trim());

                  if (amount == null || amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Enter a valid budget amount.'),
                      ),
                    );
                    return;
                  }

                  if (budgetType == 'category' && selectedCategory == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Select an expense category.'),
                      ),
                    );
                    return;
                  }

                  final budget = BudgetModel(
                    category: budgetType == 'overall' ? null : selectedCategory,
                    amount: amount,
                    month: selectedMonth,
                    year: selectedYear,
                  );

                  try {
                    await ref.read(budgetsProvider.notifier).addBudget(budget);

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Could not save budget. It may already exist.',
                          ),
                        ),
                      );
                    }
                  }
                },
                child: const Text('Save Budget'),
              ),
            ],
          );
        },
      );
    },
  );

  amountController.dispose();
}
