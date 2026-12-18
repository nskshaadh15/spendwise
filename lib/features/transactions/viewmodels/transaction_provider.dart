import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sync_events.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/repositories/transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository();
});

final transactionsProvider =
    AsyncNotifierProvider<TransactionsNotifier, List<TransactionModel>>(
      TransactionsNotifier.new,
    );

class TransactionsNotifier extends AsyncNotifier<List<TransactionModel>> {
  StreamSubscription<void>? _syncSubscription;

  @override
  Future<List<TransactionModel>> build() async {
    final repository = ref.read(transactionRepositoryProvider);

    // Listen for background sync completion.
    _syncSubscription = SyncEvents.onSyncCompleted.listen((_) async {
      try {
        final transactions = await repository.getTransactions();
        state = AsyncData(transactions);
      } catch (error) {
        // Keep the existing state if refreshing fails.
      }
    });

    ref.onDispose(() {
      _syncSubscription?.cancel();
    });

    // Load locally stored transactions.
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
      // Keep locally stored transactions.
    }

    state = AsyncData(await repository.getTransactions());
  }
}
