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

    // Historical records are not uploaded automatically.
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

  // DELETE: Queue cloud deletion for cloud-linked records.
  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final existing = await db.query(
      'financial_transactions',
      columns: ['remote_id'],
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [id, userId],
      limit: 1,
    );

    if (existing.isEmpty) return 0;

    final remoteId = existing.first['remote_id'] as String?;

    if (remoteId == null) {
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

  // UPLOAD / UPDATE / DELETE pending cloud changes.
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

    debugPrint('Starting transaction sync...');
    debugPrint('Pending records: ${pendingRecords.length}');

    for (final record in pendingRecords) {
      final localId = record['id'] as int;
      final remoteId = record['remote_id'] as String?;
      final status = record['sync_status'] as String;

      if (remoteId == null) {
        debugPrint('Skipping local record $localId: missing remote ID.');
        continue;
      }

      try {
        if (status == 'pending_delete') {
          await _supabase
              .from('transactions')
              .delete()
              .eq('id', remoteId)
              .eq('user_id', userId);

          await db.delete(
            'financial_transactions',
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Cloud deletion successful: $remoteId');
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
        debugPrint('TRANSACTION SYNC FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Transaction sync finished.');
  }
}
