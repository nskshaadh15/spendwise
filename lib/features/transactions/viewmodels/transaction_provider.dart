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
  @override
  Future<List<TransactionModel>> build() async {
    final repository = ref.read(transactionRepositoryProvider);

    // Load local data first.
    await repository.getTransactions();

    // Attempt cloud synchronisation.
    try {
      await repository.syncAll();
    } catch (error) {
      // Keep local data available if cloud sync fails.
    }

    // Return refreshed local data.
    return repository.getTransactions();
  }

  // CREATE
  Future<void> addTransaction(TransactionModel transaction) async {
    final repository = ref.read(transactionRepositoryProvider);

    await repository.addTransaction(transaction);

    state = AsyncData(await repository.getTransactions());
  }

  // UPDATE
  Future<void> updateTransaction(TransactionModel transaction) async {
    final repository = ref.read(transactionRepositoryProvider);

    await repository.updateTransaction(transaction);

    state = AsyncData(await repository.getTransactions());
  }

  // DELETE
  Future<void> deleteTransaction(int id) async {
    final repository = ref.read(transactionRepositoryProvider);

    await repository.deleteTransaction(id);

    state = AsyncData(await repository.getTransactions());
  }

  // MANUAL REFRESH AND TWO-WAY SYNC
  Future<void> refreshAndSync() async {
    final repository = ref.read(transactionRepositoryProvider);

    try {
      await repository.syncAll();
    } catch (error) {
      // Keep the locally stored transactions.
    }

    state = AsyncData(await repository.getTransactions());
  }
}
