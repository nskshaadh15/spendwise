import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  static const Uuid _uuid = Uuid();

  String get _userId {
    final id = _supabase.auth.currentUser?.id;

    if (id == null) {
      throw Exception('No authenticated user found.');
    }

    return id;
  }

  // CREATE: Save locally first, then synchronise.
  Future<int> addTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final remoteId = _uuid.v4();

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = userId
      ..['remote_id'] = remoteId
      ..['sync_status'] = 'pending'
      ..['is_deleted'] = 0;

    final localId = await db.insert(
      'financial_transactions',
      data,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );

    await syncPendingChanges();

    return localId;
  }

  // READ: Load active local transactions.
  Future<List<TransactionModel>> getTransactions() async {
    final db = await _appDatabase.database;

    final maps = await db.query(
      'financial_transactions',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [_userId],
      orderBy: 'date DESC',
    );

    return maps.map(TransactionModel.fromMap).toList();
  }

  // UPDATE: Update local transaction and queue cloud update.
  Future<int> updateTransaction(TransactionModel transaction) async {
    if (transaction.id == null) {
      throw ArgumentError('Transaction ID is required.');
    }

    final db = await _appDatabase.database;
    final userId = _userId;

    final existing = await db.query(
      'financial_transactions',
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [transaction.id, userId],
      limit: 1,
    );

    if (existing.isEmpty) return 0;

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final oldStatus = record['sync_status'] as String?;

    final newStatus = remoteId == null || oldStatus == 'local_only'
        ? 'local_only'
        : 'pending';

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = userId
      ..['remote_id'] = remoteId
      ..['sync_status'] = newStatus
      ..['is_deleted'] = 0;

    final result = await db.update(
      'financial_transactions',
      data,
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [transaction.id, userId],
    );

    if (result > 0 && newStatus == 'pending') {
      await syncPendingChanges();
    }

    return result;
  }

  // DELETE: Mark the local transaction for cloud soft deletion.
  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final existing = await db.query(
      'financial_transactions',
      columns: ['remote_id', 'sync_status'],
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [id, userId],
      limit: 1,
    );

    if (existing.isEmpty) return 0;

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final status = record['sync_status'] as String?;

    // Local-only records have no cloud record.
    if (remoteId == null || status == 'local_only') {
      return db.delete(
        'financial_transactions',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
      );
    }

    final result = await db.update(
      'financial_transactions',
      {'is_deleted': 1, 'sync_status': 'pending_delete'},
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );

    if (result > 0) {
      await syncPendingChanges();
    }

    return result;
  }

  // UPLOAD pending local changes.
  Future<void> syncPendingChanges() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final pendingRecords = await db.query(
      'financial_transactions',
      where: '''
        user_id = ?
        AND sync_status IN ('pending', 'pending_delete')
      ''',
      whereArgs: [userId],
    );

    debugPrint('Starting transaction upload...');
    debugPrint('Pending records: ${pendingRecords.length}');

    for (final record in pendingRecords) {
      final localId = record['id'] as int;
      final remoteId = record['remote_id'] as String?;
      final status = record['sync_status'] as String;

      if (remoteId == null) {
        debugPrint('Skipping record $localId: missing remote ID.');
        continue;
      }

      try {
        if (status == 'pending_delete') {
          final response = await _supabase
              .from('transactions')
              .update({'is_deleted': true})
              .eq('id', remoteId)
              .eq('user_id', userId)
              .select('id, is_deleted');

          debugPrint('SOFT DELETE RESPONSE: $response');

          if (response.isEmpty) {
            debugPrint(
              'SOFT DELETE FAILED: No matching cloud record found. '
              'Remote ID: $remoteId',
            );
            continue;
          }

          await db.update(
            'financial_transactions',
            {'is_deleted': 1, 'sync_status': 'synced'},
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('SOFT DELETE VERIFIED: $remoteId');
          continue;
        }

        final payload = {
          'id': remoteId,
          'user_id': userId,
          'title': record['title'],
          'amount': record['amount'],
          'type': record['type'],
          'category': record['category'],
          'transaction_date': DateTime.parse(record['date'] as String)
              .toIso8601String()
              .split('T')
              .first,
          'note': record['note'],
          'is_deleted': false,
        };

        await _supabase.from('transactions').upsert(payload, onConflict: 'id');

        await db.update(
          'financial_transactions',
          {'sync_status': 'synced'},
          where: 'id = ? AND user_id = ?',
          whereArgs: [localId, userId],
        );

        debugPrint('Cloud upload successful: $remoteId');
      } catch (error, stackTrace) {
        debugPrint('TRANSACTION UPLOAD FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Transaction upload finished.');
  }

  // DOWNLOAD: Merge cloud records into SQLite.
  Future<void> downloadCloudTransactions() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    try {
      final cloudRecords = await _supabase
          .from('transactions')
          .select()
          .eq('user_id', userId);

      debugPrint('Cloud transactions found: ${cloudRecords.length}');

      for (final cloudRecord in cloudRecords) {
        final remoteId = cloudRecord['id'] as String;
        final cloudDeleted = cloudRecord['is_deleted'] == true;

        final existing = await db.query(
          'financial_transactions',
          where: 'remote_id = ? AND user_id = ?',
          whereArgs: [remoteId, userId],
          limit: 1,
        );

        // Handle cloud deletion.
        if (cloudDeleted) {
          if (existing.isNotEmpty) {
            final localRecord = existing.first;
            final localStatus = localRecord['sync_status'] as String?;

            // Do not overwrite pending local changes.
            if (localStatus == 'synced' || localStatus == 'local_only') {
              await db.update(
                'financial_transactions',
                {'is_deleted': 1, 'sync_status': 'synced'},
                where: 'id = ? AND user_id = ?',
                whereArgs: [localRecord['id'], userId],
              );

              debugPrint('Applied cloud deletion: $remoteId');
            }
          }

          continue;
        }

        final transactionDate = DateTime.parse(
          cloudRecord['transaction_date'] as String,
        );

        final localData = {
          'user_id': userId,
          'title': cloudRecord['title'],
          'amount': (cloudRecord['amount'] as num).toDouble(),
          'type': cloudRecord['type'],
          'category': cloudRecord['category'],
          'date': transactionDate.toIso8601String(),
          'note': cloudRecord['note'],
          'remote_id': remoteId,
          'sync_status': 'synced',
          'is_deleted': 0,
        };

        if (existing.isEmpty) {
          await db.insert(
            'financial_transactions',
            localData,
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );

          debugPrint('Downloaded transaction: $remoteId');
        } else {
          final localRecord = existing.first;
          final localId = localRecord['id'] as int;
          final localStatus = localRecord['sync_status'] as String?;

          // Preserve unsynchronised local changes.
          if (localStatus != 'synced') {
            debugPrint(
              'Preserving local transaction $localId '
              'with status $localStatus',
            );
            continue;
          }

          await db.update(
            'financial_transactions',
            localData,
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Updated local transaction: $remoteId');
        }
      }

      debugPrint('Cloud download finished.');
    } catch (error, stackTrace) {
      debugPrint('TRANSACTION DOWNLOAD FAILED: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // FULL TWO-WAY SYNCHRONISATION.
  Future<void> syncAll() async {
    debugPrint('========== FULL TRANSACTION SYNC ==========');

    await syncPendingChanges();
    await downloadCloudTransactions();

    debugPrint('Full transaction sync finished.');
    debugPrint('===========================================');
  }
}
