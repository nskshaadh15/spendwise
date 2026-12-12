import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../models/budget_model.dart';

class BudgetRepository {
  Future<Database> get _db async {
    return AppDatabase.instance.database;
  }

  String get _userId {
    final userId = Supabase.instance.client.auth.currentUser?.id;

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
      where: 'user_id = ? AND month = ? AND year = ?',
      whereArgs: [_userId, month, year],
      orderBy: 'category ASC',
    );

    // Temporary debugging
    debugPrint('========== BUDGET DEBUG ==========');
    debugPrint('Current User ID: $_userId');
    debugPrint('Requested Month: $month');
    debugPrint('Requested Year: $year');
    debugPrint('Records Found: ${result.length}');
    debugPrint('Database Records: $result');
    debugPrint('==================================');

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
          ? 'user_id = ? AND category IS NULL AND month = ? AND year = ?'
          : 'user_id = ? AND category = ? AND month = ? AND year = ?',
      whereArgs: category == null
          ? [_userId, month, year]
          : [_userId, category, month, year],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return BudgetModel.fromMap(result.first);
  }

  // Add a new budget.
  Future<int> addBudget(BudgetModel budget) async {
    final db = await _db;

    final data = budget.toMap()
      ..remove('id')
      ..['user_id'] = _userId;

    return db.insert('budgets', data);
  }

  // Update an existing budget.
  Future<int> updateBudget(BudgetModel budget) async {
    if (budget.id == null) {
      throw ArgumentError('Budget ID is required for updating.');
    }

    final db = await _db;

    final data = budget.toMap()
      ..remove('id')
      ..['user_id'] = _userId;

    return db.update(
      'budgets',
      data,
      where: 'id = ? AND user_id = ?',
      whereArgs: [budget.id, _userId],
    );
  }

  // Delete a budget.
  Future<int> deleteBudget(int id) async {
    final db = await _db;

    return db.delete(
      'budgets',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, _userId],
    );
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
