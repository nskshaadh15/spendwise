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

    if (remoteId == null || status == 'local_only') {
      return db.delete(
        'budgets',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
      );
    }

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

  // Upload pending local changes to Supabase.
  Future<void> syncPendingChanges() async {
    final db = await _db;
    final userId = _userId;

    final pendingRecords = await db.query(
      'budgets',
      where: "user_id = ? AND sync_status IN ('pending', 'pending_delete')",
      whereArgs: [userId],
    );

    debugPrint('========== BUDGET UPLOAD ==========');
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
          final response = await _supabase
              .from('budgets')
              .update({'is_deleted': true})
              .eq('id', remoteId)
              .eq('user_id', userId)
              .select('id');

          if (response.isEmpty) {
            debugPrint('Budget deletion not confirmed: $remoteId');
            continue;
          }

          await db.update(
            'budgets',
            {'sync_status': 'synced'},
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Budget soft deletion synced: $remoteId');
          continue;
        }

        final payload = {
          'id': remoteId,
          'user_id': userId,
          'category': record['category'],
          'amount': record['amount'],
          'month': record['month'],
          'year': record['year'],
          'is_deleted': false,
        };

        await _supabase.from('budgets').upsert(payload, onConflict: 'id');

        await db.update(
          'budgets',
          {'sync_status': 'synced'},
          where: 'id = ? AND user_id = ?',
          whereArgs: [localId, userId],
        );

        debugPrint('Budget upload successful: $remoteId');
      } catch (error, stackTrace) {
        debugPrint('BUDGET UPLOAD FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Budget upload finished.');
    debugPrint('==================================');
  }

  // Download cloud budgets without overwriting pending local changes.
  Future<void> downloadCloudBudgets() async {
    final db = await _db;
    final userId = _userId;

    try {
      final cloudBudgets = await _supabase
          .from('budgets')
          .select()
          .eq('user_id', userId);

      debugPrint('Cloud budgets found: ${cloudBudgets.length}');

      for (final cloud in cloudBudgets) {
        final remoteId = cloud['id'] as String;
        final isDeleted = cloud['is_deleted'] == true;

        final localRecords = await db.query(
          'budgets',
          where: 'remote_id = ? AND user_id = ?',
          whereArgs: [remoteId, userId],
          limit: 1,
        );

        if (localRecords.isNotEmpty) {
          final local = localRecords.first;
          final localId = local['id'] as int;
          final localStatus = local['sync_status'] as String?;

          // Do not overwrite changes waiting to upload.
          if (localStatus == 'pending' || localStatus == 'pending_delete') {
            continue;
          }

          if (isDeleted) {
            await db.update(
              'budgets',
              {'is_deleted': 1, 'sync_status': 'synced'},
              where: 'id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );

            debugPrint('Local budget deletion applied: $remoteId');
          } else {
            await db.update(
              'budgets',
              {
                'category': cloud['category'],
                'amount': (cloud['amount'] as num).toDouble(),
                'month': cloud['month'],
                'year': cloud['year'],
                'is_deleted': 0,
                'sync_status': 'synced',
              },
              where: 'id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );

            debugPrint('Local budget updated: $remoteId');
          }

          continue;
        }

        // Do not download deleted records that are not on this device.
        if (isDeleted) continue;

        // Check for a local budget with the same natural key.
        final matchingLocal = await db.query(
          'budgets',
          where: '''
            user_id = ?
            AND month = ?
            AND year = ?
            AND category IS ?
            AND is_deleted = 0
          ''',
          whereArgs: [userId, cloud['month'], cloud['year'], cloud['category']],
          limit: 1,
        );

        if (matchingLocal.isNotEmpty) {
          final local = matchingLocal.first;
          final localStatus = local['sync_status'] as String?;

          // Preserve local unsynced or local-only budgets.
          if (localStatus != 'synced') continue;

          await db.update(
            'budgets',
            {
              'remote_id': remoteId,
              'category': cloud['category'],
              'amount': (cloud['amount'] as num).toDouble(),
              'month': cloud['month'],
              'year': cloud['year'],
              'sync_status': 'synced',
              'is_deleted': 0,
            },
            where: 'id = ? AND user_id = ?',
            whereArgs: [local['id'], userId],
          );

          continue;
        }

        await db.insert('budgets', {
          'user_id': userId,
          'remote_id': remoteId,
          'category': cloud['category'],
          'amount': (cloud['amount'] as num).toDouble(),
          'month': cloud['month'],
          'year': cloud['year'],
          'sync_status': 'synced',
          'is_deleted': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        debugPrint('New cloud budget downloaded: $remoteId');
      }

      debugPrint('Cloud budget download finished.');
    } catch (error, stackTrace) {
      debugPrint('BUDGET DOWNLOAD FAILED: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // Complete two-way budget synchronisation.
  Future<void> syncAll() async {
    await syncPendingChanges();
    await downloadCloudBudgets();
  }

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
