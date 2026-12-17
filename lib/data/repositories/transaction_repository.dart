import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;

  String get _userId {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('No authenticated user found.');
    }

    return userId;
  }

  // CREATE: Save locally and mark for cloud synchronisation.
  Future<int> addTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = _userId
      ..['remote_id'] = null
      ..['sync_status'] = 'pending'
      ..['is_deleted'] = 0;

    return db.insert(
      'financial_transactions',
      data,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // READ: Return active transactions for the current user.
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

  // UPDATE: Save locally and mark for synchronisation.
  Future<int> updateTransaction(TransactionModel transaction) async {
    if (transaction.id == null) {
      throw ArgumentError('Transaction ID is required for updating.');
    }

    final db = await _appDatabase.database;

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = _userId
      ..['sync_status'] = 'pending'
      ..['is_deleted'] = 0;

    return db.update(
      'financial_transactions',
      data,
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [transaction.id, _userId],
    );
  }

  // DELETE: Soft-delete so the cloud deletion can happen later.
  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;

    return db.update(
      'financial_transactions',
      {'is_deleted': 1, 'sync_status': 'pending_delete'},
      where: 'id = ? AND user_id = ? AND is_deleted = 0',
      whereArgs: [id, _userId],
    );
  }
}
