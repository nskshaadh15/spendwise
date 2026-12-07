import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/transaction_model.dart';

class TransactionRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;

  // CREATE: Save a new transaction.
  Future<int> addTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;

    return await db.insert(
      'financial_transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // READ: Get all transactions.
  Future<List<TransactionModel>> getTransactions() async {
    final db = await _appDatabase.database;

    final List<Map<String, dynamic>> maps = await db.query(
      'financial_transactions',
      orderBy: 'date DESC',
    );

    return maps.map((map) => TransactionModel.fromMap(map)).toList();
  }

  // UPDATE: Update an existing transaction.
  Future<int> updateTransaction(TransactionModel transaction) async {
    if (transaction.id == null) {
      throw ArgumentError('Transaction ID is required for updating.');
    }

    final db = await _appDatabase.database;

    return await db.update(
      'financial_transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  // DELETE: Delete a transaction by its ID.
  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;

    return await db.delete(
      'financial_transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
