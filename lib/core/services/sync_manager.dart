import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../data/repositories/transaction_repository.dart';
import '../../data/repositories/budget_repository.dart';
import '../../data/repositories/category_repository.dart';
import 'connectivity_service.dart';

class SyncManager with WidgetsBindingObserver {
  SyncManager._();

  static final SyncManager instance = SyncManager._();

  final ConnectivityService _connectivity = ConnectivityService.instance;

  final TransactionRepository _transactionRepository = TransactionRepository();

  final BudgetRepository _budgetRepository = BudgetRepository();

  final CategoryRepository _categoryRepository = CategoryRepository();

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _initialized = false;
  bool _syncInProgress = false;

  // Initialize automatic synchronisation.
  Future<void> initialize() async {
    if (_initialized) return;

    _initialized = true;

    WidgetsBinding.instance.addObserver(this);

    // Listen for connectivity changes.
    _subscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        final hasNetwork = results.any(
          (result) => result != ConnectivityResult.none,
        );

        if (hasNetwork) {
          debugPrint('Network connection detected.');
          syncAll();
        } else {
          debugPrint('Device is offline.');
        }
      },
      onError: (error) {
        debugPrint('Connectivity listener error: $error');
      },
    );

    // Attempt synchronisation when the app starts.
    await syncAll();
  }

  // Retry when the app returns to the foreground.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('App resumed. Checking synchronisation.');
      syncAll();
    }
  }

  // Synchronise all modules.
  Future<void> syncAll() async {
    if (_syncInProgress) {
      debugPrint('Sync already running. Skipping duplicate request.');
      return;
    }

    _syncInProgress = true;

    try {
      final hasNetwork = await _connectivity.hasConnection();

      if (!hasNetwork) {
        debugPrint('No network. Sync postponed.');
        return;
      }

      debugPrint('========== STARTING APP SYNC ==========');

      // Transactions: upload and download.
      try {
        await _transactionRepository.syncAll();
      } catch (error, stackTrace) {
        debugPrint('Transaction sync error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      // Budgets: upload pending changes.
      try {
        await _budgetRepository.syncPendingChanges();
      } catch (error, stackTrace) {
        debugPrint('Budget sync error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      // Categories: upload pending changes.
      try {
        await _categoryRepository.syncPendingChanges();
      } catch (error, stackTrace) {
        debugPrint('Category sync error: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      debugPrint('========== APP SYNC FINISHED ==========');
    } catch (error, stackTrace) {
      debugPrint('General sync error: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _syncInProgress = false;
    }
  }

  // Stop listeners when no longer required.
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;

    WidgetsBinding.instance.removeObserver(this);

    _initialized = false;
  }
}
