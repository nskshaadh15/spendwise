import 'dart:async';

import 'sync_events.dart';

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
  bool _syncRequested = false;

  Future<void> initialize() async {
    if (_initialized) return;

    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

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

    // Initial synchronisation.
    await syncAll();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      debugPrint('App resumed. Checking synchronisation.');
      syncAll();
    }
  }

  Future<void> syncAll() async {
    // Queue another sync if one is already running.
    if (_syncInProgress) {
      debugPrint('Sync already running. Queueing another sync.');
      _syncRequested = true;
      return;
    }

    _syncInProgress = true;

    try {
      do {
        // Reset the queued request before starting this cycle.
        _syncRequested = false;

        final hasNetwork = await _connectivity.hasConnection();

        if (!hasNetwork) {
          debugPrint('No network. Sync postponed.');
          break;
        }

        debugPrint('========== STARTING APP SYNC ==========');

        try {
          await _transactionRepository.syncAll();
        } catch (error, stackTrace) {
          debugPrint('Transaction sync error: $error');
          debugPrintStack(stackTrace: stackTrace);
        }

        try {
          await _budgetRepository.syncAll();
        } catch (error, stackTrace) {
          debugPrint('Budget sync error: $error');
          debugPrintStack(stackTrace: stackTrace);
        }

        try {
          await _categoryRepository.syncAll();
        } catch (error, stackTrace) {
          debugPrint('Category sync error: $error');
          debugPrintStack(stackTrace: stackTrace);
        }

        // Notify active providers to reload their local data.
        SyncEvents.notifySyncCompleted();

        debugPrint('========== APP SYNC FINISHED ==========');

        // Repeat once if another request arrived during this cycle.
      } while (_syncRequested);
    } catch (error, stackTrace) {
      debugPrint('General sync error: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _syncInProgress = false;
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;

    WidgetsBinding.instance.removeObserver(this);

    _initialized = false;
  }
}
