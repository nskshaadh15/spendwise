import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  Future<List<BudgetModel>> build() async {
    _repository = ref.read(budgetRepositoryProvider);

    final now = DateTime.now();

    return _repository.getBudgets(month: now.month, year: now.year);
  }

  Future<void> addBudget(BudgetModel budget) async {
    await _repository.addBudget(budget);
    await refreshBudgets();
  }

  Future<void> updateBudget(BudgetModel budget) async {
    await _repository.updateBudget(budget);
    await refreshBudgets();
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
    final now = DateTime.now();

    state = const AsyncLoading();

    state = await AsyncValue.guard(
      () => _repository.getBudgets(month: now.month, year: now.year),
    );
  }
}
