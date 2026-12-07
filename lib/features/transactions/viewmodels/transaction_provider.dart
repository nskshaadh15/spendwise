import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';

// Repository provider
final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository();
});

// Transactions state provider
final transactionsProvider =
    AsyncNotifierProvider<TransactionsNotifier, List<TransactionModel>>(
      TransactionsNotifier.new,
    );

class TransactionsNotifier extends AsyncNotifier<List<TransactionModel>> {
  late final TransactionRepository _repository;

  @override
  Future<List<TransactionModel>> build() async {
    _repository = ref.read(transactionRepositoryProvider);
    return _repository.getTransactions();
  }

  // Add transaction
  Future<void> addTransaction(TransactionModel transaction) async {
    await _repository.addTransaction(transaction);
    ref.invalidateSelf();
    await future;
  }

  // Update transaction
  Future<void> updateTransaction(TransactionModel transaction) async {
    await _repository.updateTransaction(transaction);
    ref.invalidateSelf();
    await future;
  }

  // Delete transaction
  Future<void> deleteTransaction(int id) async {
    await _repository.deleteTransaction(id);
    ref.invalidateSelf();
    await future;
  }
}
