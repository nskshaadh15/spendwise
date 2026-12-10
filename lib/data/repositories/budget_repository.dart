import '../database/app_database.dart';
import '../models/budget_model.dart';

import 'package:sqflite/sqflite.dart';

class BudgetRepository {
  Future<Database> get _db async {
    return AppDatabase.instance.database;
  }

  Future<List<BudgetModel>> getBudgets({
    required int month,
    required int year,
  }) async {
    final db = await _db;

    final result = await db.query(
      'budgets',
      where: 'month = ? AND year = ?',
      whereArgs: [month, year],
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
          ? 'category IS NULL AND month = ? AND year = ?'
          : 'category = ? AND month = ? AND year = ?',
      whereArgs: category == null ? [month, year] : [category, month, year],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return BudgetModel.fromMap(result.first);
  }

  Future<int> addBudget(BudgetModel budget) async {
    final db = await _db;

    return db.insert('budgets', budget.toMap());
  }

  Future<int> updateBudget(BudgetModel budget) async {
    if (budget.id == null) {
      throw ArgumentError('Budget ID is required for updating.');
    }

    final db = await _db;

    return db.update(
      'budgets',
      budget.toMap()..remove('id'),
      where: 'id = ?',
      whereArgs: [budget.id],
    );
  }

  Future<int> deleteBudget(int id) async {
    final db = await _db;

    return db.delete('budgets', where: 'id = ?', whereArgs: [id]);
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
      WHERE type = 'expense'
        AND date >= ?
        AND date < ?
        ${category == null ? '' : 'AND category = ?'}
      ''',
      [startDate.toIso8601String(), endDate.toIso8601String(), ?category],
    );

    return (result.first['total'] as num).toDouble();
  }
}
