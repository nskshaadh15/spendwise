import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/models/budget_model.dart';
import '../../categories/viewmodels/category_provider.dart';
import '../viewmodels/budget_provider.dart';

// ============================================================
// BUDGETS SCREEN
// ============================================================

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  late DateTime selectedMonth;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    selectedMonth = DateTime(now.year, now.month);
  }

  // Change the selected month.
  void changeMonth(int difference) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year,
        selectedMonth.month + difference,
      );
    });

    ref
        .read(budgetsProvider.notifier)
        .loadBudgets(month: selectedMonth.month, year: selectedMonth.year);
  }

  // Open the add/edit budget dialog.
  Future<void> openBudgetDialog({BudgetModel? budget}) async {
    final result = await showBudgetDialog(
      context: context,
      initialMonth: budget == null
          ? selectedMonth
          : DateTime(budget.year, budget.month),
      existingBudget: budget,
    );

    if (!mounted || result == null) return;

    setState(() {
      selectedMonth = DateTime(result.year, result.month);
    });

    await ref
        .read(budgetsProvider.notifier)
        .loadBudgets(month: result.month, year: result.year);
  }

  // Delete a budget after confirmation.
  Future<void> deleteBudget(BudgetModel budget) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Budget'),
          content: Text(
            'Are you sure you want to delete '
            '${budget.isOverall ? 'the overall budget' : budget.category}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await ref.read(budgetsProvider.notifier).deleteBudget(budget.id!);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Budget deleted successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete budget: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final budgetsAsync = ref.watch(budgetsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => openBudgetDialog(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // Month navigation.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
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
          ),

          const Divider(height: 1),

          Expanded(
            child: budgetsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading budgets: $error'),
                ),
              ),
              data: (budgets) {
                if (budgets.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 55,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No budgets for this month.',
                          style: TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        const Text('Tap + to create a budget.'),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: budgets.length,
                  itemBuilder: (context, index) {
                    final budget = budgets[index];

                    return BudgetCard(
                      budget: budget,
                      onEdit: () => openBudgetDialog(budget: budget),
                      onDelete: () => deleteBudget(budget),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// BUDGET CARD
// ============================================================

class BudgetCard extends ConsumerWidget {
  final BudgetModel budget;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const BudgetCard({
    super.key,
    required this.budget,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  budget.isOverall
                      ? Icons.account_balance_wallet
                      : Icons.category,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    budget.isOverall
                        ? 'Overall Monthly Budget'
                        : budget.category ?? 'Category Budget',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit budget',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete budget',
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text('Budget limit: LKR ${budget.amount.toStringAsFixed(2)}'),

            const SizedBox(height: 12),

            FutureBuilder<double>(
              future: ref
                  .read(budgetsProvider.notifier)
                  .getSpentAmount(
                    category: budget.category,
                    month: budget.month,
                    year: budget.year,
                  ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }

                if (snapshot.hasError) {
                  return Text('Could not load spending: ${snapshot.error}');
                }

                final spent = snapshot.data ?? 0.0;
                final remaining = budget.amount - spent;

                final progress = budget.amount > 0
                    ? (spent / budget.amount).clamp(0.0, 1.0)
                    : 0.0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Spent: LKR ${spent.toStringAsFixed(2)}'),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 6),
                    Text(
                      remaining >= 0
                          ? 'Remaining: LKR ${remaining.toStringAsFixed(2)}'
                          : 'Over budget by: LKR ${remaining.abs().toStringAsFixed(2)}',
                      style: TextStyle(
                        color: remaining < 0 ? Colors.red : null,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// SHOW BUDGET DIALOG
// ============================================================

Future<DateTime?> showBudgetDialog({
  required BuildContext context,
  required DateTime initialMonth,
  BudgetModel? existingBudget,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) {
      return BudgetDialog(
        initialMonth: initialMonth,
        existingBudget: existingBudget,
      );
    },
  );
}

// ============================================================
// BUDGET DIALOG WIDGET
// ============================================================

class BudgetDialog extends ConsumerStatefulWidget {
  final DateTime initialMonth;
  final BudgetModel? existingBudget;

  const BudgetDialog({
    super.key,
    required this.initialMonth,
    this.existingBudget,
  });

  @override
  ConsumerState<BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends ConsumerState<BudgetDialog> {
  late final TextEditingController amountController;
  late final TextEditingController yearController;

  late String budgetType;
  late int selectedMonth;

  String? selectedCategory;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    final budget = widget.existingBudget;

    amountController = TextEditingController(
      text: budget?.amount.toString() ?? '',
    );

    yearController = TextEditingController(
      text: (budget?.year ?? widget.initialMonth.year).toString(),
    );

    budgetType = budget == null || budget.isOverall ? 'overall' : 'category';

    selectedCategory = budget?.category;

    selectedMonth = budget?.month ?? widget.initialMonth.month;
  }

  // Controllers are disposed only when this widget is removed.
  @override
  void dispose() {
    amountController.dispose();
    yearController.dispose();
    super.dispose();
  }

  // Display a message.
  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Save a new budget or update an existing budget.
  Future<void> saveBudget() async {
    if (isSaving) return;

    final amount = double.tryParse(amountController.text.trim());

    if (amount == null || amount <= 0) {
      showMessage('Enter a valid budget amount.');
      return;
    }

    if (budgetType == 'category' && selectedCategory == null) {
      showMessage('Select an expense category.');
      return;
    }

    final year = int.tryParse(yearController.text.trim());

    if (year == null || year < 2000 || year > 2100) {
      showMessage('Enter a valid year (2000–2100).');
      return;
    }

    final category = budgetType == 'overall' ? null : selectedCategory;

    setState(() {
      isSaving = true;
    });

    try {
      final repository = ref.read(budgetRepositoryProvider);

      // Check for an existing budget.
      final existing = await repository.getBudget(
        category: category,
        month: selectedMonth,
        year: year,
      );

      if (!mounted) return;

      if (existing != null && existing.id != widget.existingBudget?.id) {
        showMessage('A budget for this category and month already exists.');

        setState(() {
          isSaving = false;
        });

        return;
      }

      final budget = BudgetModel(
        id: widget.existingBudget?.id,
        category: category,
        amount: amount,
        month: selectedMonth,
        year: year,
      );

      final notifier = ref.read(budgetsProvider.notifier);

      if (widget.existingBudget == null) {
        await notifier.addBudget(budget);
      } else {
        await notifier.updateBudget(budget);
      }

      if (!mounted) return;

      Navigator.pop(context, DateTime(year, selectedMonth));
    } catch (error) {
      if (!mounted) return;

      showMessage('Could not save budget: $error');

      setState(() {
        isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return AlertDialog(
      title: Text(
        widget.existingBudget == null ? 'Add Monthly Budget' : 'Edit Budget',
      ),

      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Budget type.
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
              onChanged: isSaving
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        budgetType = value;
                        selectedCategory = null;
                      });
                    },
            ),

            // Category selection.
            if (budgetType == 'category') ...[
              const SizedBox(height: 16),

              categoriesAsync.when(
                loading: () => const CircularProgressIndicator(),

                error: (error, stack) {
                  return Text('Could not load categories: $error');
                },

                data: (categories) {
                  final expenseCategories = categories
                      .where((category) => category.type == 'expense')
                      .toList();

                  final categoryExists = expenseCategories.any(
                    (category) => category.name == selectedCategory,
                  );

                  return DropdownButtonFormField<String>(
                    initialValue: categoryExists ? selectedCategory : null,
                    decoration: const InputDecoration(
                      labelText: 'Expense Category',
                      border: OutlineInputBorder(),
                    ),
                    items: expenseCategories.map((category) {
                      return DropdownMenuItem<String>(
                        value: category.name,
                        child: Text(category.name),
                      );
                    }).toList(),
                    onChanged: isSaving
                        ? null
                        : (value) {
                            setState(() {
                              selectedCategory = value;
                            });
                          },
                  );
                },
              ),
            ],

            const SizedBox(height: 16),

            // Budget amount.
            TextField(
              controller: amountController,
              enabled: !isSaving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Budget Amount (LKR)',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            // Budget month.
            DropdownButtonFormField<int>(
              initialValue: selectedMonth,
              decoration: const InputDecoration(
                labelText: 'Month',
                border: OutlineInputBorder(),
              ),
              items: List.generate(12, (index) {
                final month = index + 1;

                return DropdownMenuItem<int>(
                  value: month,
                  child: Text(DateFormat('MMMM').format(DateTime(2000, month))),
                );
              }),
              onChanged: isSaving
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() {
                        selectedMonth = value;
                      });
                    },
            ),

            const SizedBox(height: 16),

            // Budget year.
            TextField(
              controller: yearController,
              enabled: !isSaving,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Year',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),

      actions: [
        TextButton(
          onPressed: isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: isSaving ? null : saveBudget,
          child: isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  widget.existingBudget == null
                      ? 'Save Budget'
                      : 'Update Budget',
                ),
        ),
      ],
    );
  }
}
