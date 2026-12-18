import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sync_events.dart';
import '../../../data/models/budget_model.dart';
import '../../../data/repositories/budget_repository.dart';

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository();
});

final budgetsProvider =
    AsyncNotifierProvider<BudgetsNotifier, List<BudgetModel>>(
      BudgetsNotifier.new,
    );

class BudgetsNotifier extends AsyncNotifier<List<BudgetModel>> {
  late BudgetRepository _repository;

  late int _selectedMonth;
  late int _selectedYear;

  StreamSubscription<void>? _syncSubscription;

  @override
  Future<List<BudgetModel>> build() async {
    _repository = ref.read(budgetRepositoryProvider);

    final now = DateTime.now();

    _selectedMonth = now.month;
    _selectedYear = now.year;

    // Listen for background synchronisation.
    _syncSubscription = SyncEvents.onSyncCompleted.listen((_) async {
      try {
        final budgets = await _repository.getBudgets(
          month: _selectedMonth,
          year: _selectedYear,
        );

        state = AsyncData(budgets);
      } catch (error) {
        // Preserve the current state if refresh fails.
      }
    });

    ref.onDispose(() {
      _syncSubscription?.cancel();
    });

    return _repository.getBudgets(month: _selectedMonth, year: _selectedYear);
  }

  Future<void> loadBudgets({required int month, required int year}) async {
    _selectedMonth = month;
    _selectedYear = year;

    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getBudgets(month: _selectedMonth, year: _selectedYear),
    );
  }

  Future<void> addBudget(BudgetModel budget) async {
    await _repository.addBudget(budget);

    await loadBudgets(month: budget.month, year: budget.year);
  }

  Future<void> updateBudget(BudgetModel budget) async {
    await _repository.updateBudget(budget);

    await loadBudgets(month: budget.month, year: budget.year);
  }

  Future<void> deleteBudget(int id) async {
    await _repository.deleteBudget(id);

    await refreshBudgets();
  }

  Future<double> getSpentAmount({
    required String? category,
    required int month,
    required int year,
  }) {
    return _repository.getSpentAmount(
      category: category,
      month: month,
      year: year,
    );
  }

  Future<void> refreshBudgets() async {
    await loadBudgets(month: _selectedMonth, year: _selectedYear);
  }
}
