import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/budget_model.dart';

class BudgetRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  static const Uuid _uuid = Uuid();

  Future<Database> get _db async => _appDatabase.database;

  String get _userId {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('No authenticated user found.');
    }

    return userId;
  }

  // Get budgets for a specific month and year.
  Future<List<BudgetModel>> getBudgets({
    required int month,
    required int year,
  }) async {
    final db = await _db;

    final result = await db.query(
      'budgets',
      where: 'user_id = ? AND month = ? AND year = ? AND is_deleted = 0',
      whereArgs: [_userId, month, year],
      orderBy: 'category ASC',
    );

    return result.map(BudgetModel.fromMap).toList();
  }

  // Get one budget by category, month and year.
  Future<BudgetModel?> getBudget({
    required String? category,
    required int month,
    required int year,
  }) async {
    final db = await _db;

    final result = await db.query(
      'budgets',
      where: category == null
          ? 'user_id = ? AND category IS NULL AND month = ? AND year = ? AND is_deleted = 0'
          : 'user_id = ? AND category = ? AND month = ? AND year = ? AND is_deleted = 0',
      whereArgs: category == null
          ? [_userId, month, year]
          : [_userId, category, month, year],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return BudgetModel.fromMap(result.first);
  }

  // Add a new budget locally, then attempt cloud sync.
  Future<int> addBudget(BudgetModel budget) async {
    final db = await _db;
    final userId = _userId;

    final data = budget.toMap()
      ..remove('id')
      ..['user_id'] = userId
      ..['remote_id'] = _uuid.v4()
      ..['sync_status'] = 'pending'
      ..['is_deleted'] = 0;

    final localId = await db.insert(
      'budgets',
      data,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    await syncPendingChanges();

    return localId;
  }

  // Update a budget locally, then attempt cloud sync.
  Future<int> updateBudget(BudgetModel budget) async {
    if (budget.id == null) {
      throw ArgumentError('Budget ID is required for updating.');
    }

    final db = await _db;
    final userId = _userId;

    final existing = await db.query(
      'budgets',
      columns: ['remote_id', 'sync_status'],
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [budget.id, userId],
      limit: 1,
    );

    if (existing.isEmpty) return 0;

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final oldStatus = record['sync_status'] as String?;

    final newStatus = remoteId == null || oldStatus == 'local_only'
        ? 'local_only'
        : 'pending';

    final data = budget.toMap()
      ..remove('id')
      ..['user_id'] = userId
      ..['remote_id'] = remoteId
      ..['sync_status'] = newStatus
      ..['is_deleted'] = 0;

    final result = await db.update(
      'budgets',
      data,
      where: 'id = ? AND user_id = ?',
      whereArgs: [budget.id, userId],
    );

    if (result > 0 && newStatus == 'pending') {
      await syncPendingChanges();
    }

    return result;
  }

  // Delete a budget locally and remotely when applicable.
  Future<int> deleteBudget(int id) async {
    final db = await _db;
    final userId = _userId;

    final existing = await db.query(
      'budgets',
      columns: ['remote_id', 'sync_status'],
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [id, userId],
      limit: 1,
    );

    if (existing.isEmpty) return 0;

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final status = record['sync_status'] as String?;

    // Old local-only records have no cloud record to delete.
    if (remoteId == null || status == 'local_only') {
      return db.delete(
        'budgets',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
      );
    }

    // Keep the local row until cloud deletion succeeds.
    final result = await db.update(
      'budgets',
      {'is_deleted': 1, 'sync_status': 'pending_delete'},
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );

    if (result > 0) {
      await syncPendingChanges();
    }

    return result;
  }

  // Upload pending budget changes to Supabase.
  Future<void> syncPendingChanges() async {
    final db = await _db;
    final userId = _userId;

    final pendingRecords = await db.query(
      'budgets',
      where: "user_id = ? AND sync_status IN ('pending', 'pending_delete')",
      whereArgs: [userId],
    );

    debugPrint('========== BUDGET SYNC ==========');
    debugPrint('Pending budgets: ${pendingRecords.length}');

    for (final record in pendingRecords) {
      final localId = record['id'] as int;
      final remoteId = record['remote_id'] as String?;
      final status = record['sync_status'] as String;

      if (remoteId == null) {
        debugPrint('Skipping budget $localId: missing remote ID.');
        continue;
      }

      try {
        if (status == 'pending_delete') {
          await _supabase
              .from('budgets')
              .delete()
              .eq('id', remoteId)
              .eq('user_id', userId);

          await db.delete(
            'budgets',
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Budget cloud deletion successful: $remoteId');
          continue;
        }

        final payload = {
          'id': remoteId,
          'user_id': userId,
          'category': record['category'],
          'amount': record['amount'],
          'month': record['month'],
          'year': record['year'],
        };

        await _supabase.from('budgets').upsert(payload, onConflict: 'id');

        await db.update(
          'budgets',
          {'sync_status': 'synced'},
          where: 'id = ? AND user_id = ?',
          whereArgs: [localId, userId],
        );

        debugPrint('Budget cloud upload successful: $remoteId');
      } catch (error, stackTrace) {
        debugPrint('BUDGET SYNC FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Budget sync finished.');
    debugPrint('=================================');
  }

  // Calculate spending for a specific month.
  Future<double> getSpentAmount({
    required String? category,
    required int month,
    required int year,
  }) async {
    final db = await _db;

    final startDate = DateTime(year, month, 1);
    final endDate = DateTime(year, month + 1, 1);

    final result = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM financial_transactions
      WHERE user_id = ?
        AND type = 'expense'
        AND is_deleted = 0
        AND date >= ?
        AND date < ?
        ${category == null ? '' : 'AND category = ?'}
      ''',
      [
        _userId,
        startDate.toIso8601String(),
        endDate.toIso8601String(),
        ?category,
      ],
    );

    return (result.first['total'] as num).toDouble();
  }
}
