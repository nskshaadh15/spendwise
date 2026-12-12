import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;

  // Get the currently authenticated user's ID.
  String get _userId {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('No authenticated user found.');
    }

    return userId;
  }

  // CREATE: Save a transaction for the logged-in user.
  Future<int> addTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = _userId;

    return db.insert(
      'financial_transactions',
      data,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // READ: Get only the logged-in user's transactions.
  Future<List<TransactionModel>> getTransactions() async {
    final db = await _appDatabase.database;

    final maps = await db.query(
      'financial_transactions',
      where: 'user_id = ?',
      whereArgs: [_userId],
      orderBy: 'date DESC',
    );

    return maps.map(TransactionModel.fromMap).toList();
  }

  // UPDATE: Update only the logged-in user's transaction.
  Future<int> updateTransaction(TransactionModel transaction) async {
    if (transaction.id == null) {
      throw ArgumentError('Transaction ID is required for updating.');
    }

    final db = await _appDatabase.database;

    final data = transaction.toMap()
      ..remove('id')
      ..['user_id'] = _userId;

    return db.update(
      'financial_transactions',
      data,
      where: 'id = ? AND user_id = ?',
      whereArgs: [transaction.id, _userId],
    );
  }

  // DELETE: Delete only the logged-in user's transaction.
  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;

    return db.delete(
      'financial_transactions',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, _userId],
    );
  }
}
