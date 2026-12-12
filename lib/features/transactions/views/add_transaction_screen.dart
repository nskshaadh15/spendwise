import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/transaction_model.dart';
import '../../../data/models/category_model.dart';
import '../../categories/viewmodels/category_provider.dart';
import '../viewmodels/transaction_provider.dart';

import 'package:go_router/go_router.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final TransactionModel? transaction;

  const AddTransactionScreen({super.key, this.transaction});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late String _type;
  late String _category;
  late DateTime _selectedDate;

  bool _isSaving = false;
  bool _isCategoryExpanded = false;

  @override
  void initState() {
    super.initState();

    final transaction = widget.transaction;

    _titleController = TextEditingController(text: transaction?.title ?? '');

    _amountController = TextEditingController(
      text: transaction?.amount.toString() ?? '',
    );

    _noteController = TextEditingController(text: transaction?.note ?? '');

    _type = transaction?.type ?? 'expense';
    _category = transaction?.category ?? 'Food';
    _selectedDate = transaction?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    if (_category.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final existingTransaction = widget.transaction;

      final transaction = TransactionModel(
        id: existingTransaction?.id,
        title: _titleController.text.trim(),
        amount: double.parse(_amountController.text.trim()),
        type: _type,
        category: _category,
        date: _selectedDate,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
      );

      if (existingTransaction == null) {
        await ref
            .read(transactionsProvider.notifier)
            .addTransaction(transaction);
      } else {
        await ref
            .read(transactionsProvider.notifier)
            .updateTransaction(transaction);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingTransaction == null
                ? 'Transaction saved successfully!'
                : 'Transaction updated successfully!',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save transaction: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (date != null) {
      setState(() => _selectedDate = date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.transaction != null;

    final categoriesAsync = ref.watch(categoriesProvider);

    final allCategories = categoriesAsync.asData?.value ?? <CategoryModel>[];

    final categoriesForType = allCategories
        .where((category) => category.type == _type)
        .map((category) => category.name)
        .toList();

    // Preserve an old transaction category if it was deleted.
    final availableCategories = [...categoriesForType];

    if (_category.isNotEmpty && !availableCategories.contains(_category)) {
      availableCategories.insert(0, _category);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Transaction' : 'Add Transaction'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Transaction Type',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'expense',
                    label: Text('Expense'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: 'income',
                    label: Text('Income'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (selection) {
                  final newType = selection.first;

                  final newCategories = allCategories
                      .where((category) => category.type == newType)
                      .toList();

                  setState(() {
                    _type = newType;
                    _category = newCategories.isNotEmpty
                        ? newCategories.first.name
                        : '';
                    _isCategoryExpanded = false;
                  });
                },
              ),

              const SizedBox(height: 24),

              const Text(
                'Transaction Title',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Grocery Shopping',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a transaction title';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              const Text(
                'Amount (LKR)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  hintText: 'Enter amount',
                  prefixText: 'LKR ',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = double.tryParse(value ?? '');

                  if (amount == null || !amount.isFinite || amount <= 0) {
                    return 'Enter a valid amount greater than zero';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 20),

              const Text(
                'Category',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              if (categoriesAsync.hasError)
                Text(
                  'Unable to load categories: ${categoriesAsync.error}',
                  style: const TextStyle(color: Colors.red),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap:
                          categoriesAsync.isLoading ||
                              availableCategories.isEmpty
                          ? null
                          : () {
                              setState(() {
                                _isCategoryExpanded = !_isCategoryExpanded;
                              });
                            },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                categoriesAsync.isLoading
                                    ? 'Loading categories...'
                                    : _category.isEmpty
                                    ? 'Select a category'
                                    : _category,
                              ),
                            ),
                            Icon(
                              _isCategoryExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                            ),
                          ],
                        ),
                      ),
                    ),

                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: _isCategoryExpanded ? 220 : 0,
                      margin: EdgeInsets.only(top: _isCategoryExpanded ? 6 : 0),
                      child: _isCategoryExpanded
                          ? Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey.shade400),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                itemCount: availableCategories.length,
                                itemBuilder: (context, index) {
                                  final category = availableCategories[index];

                                  return ListTile(
                                    dense: true,
                                    title: Text(category),
                                    trailing: _category == category
                                        ? const Icon(
                                            Icons.check,
                                            color: Colors.blue,
                                          )
                                        : null,
                                    onTap: () {
                                      setState(() {
                                        _category = category;
                                        _isCategoryExpanded = false;
                                      });
                                    },
                                  );
                                },
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    if (_category.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Please select a category',
                          style: TextStyle(color: Colors.red, fontSize: 12),
                        ),
                      ),
                  ],
                ),

              const SizedBox(height: 20),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    context.push('/categories');
                  },
                  icon: const Icon(Icons.settings),
                  label: const Text('Manage Categories'),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Transaction Date',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              OutlinedButton.icon(
                onPressed: _selectDate,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Note (Optional)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              TextFormField(
                controller: _noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Add a description...',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 30),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveTransaction,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : Text(
                          isEditing ? 'Update Transaction' : 'Save Transaction',
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
