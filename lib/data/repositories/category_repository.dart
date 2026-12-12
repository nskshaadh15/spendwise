import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../database/app_database.dart';
import '../models/category_model.dart';

class CategoryRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;

  String get _userId {
    final userId = Supabase.instance.client.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('No authenticated user found.');
    }

    return userId;
  }

  // Default categories for every registered user.
  final Map<String, List<String>> _defaultCategories = {
    'expense': [
      'Food',
      'Transport',
      'Shopping',
      'Bills',
      'Entertainment',
      'Health',
      'Other',
    ],
    'income': ['Salary', 'Business', 'Investment', 'Other'],
  };

  // Create missing default categories without duplicating existing ones.
  Future<void> seedDefaultCategories() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    await db.transaction((txn) async {
      for (final entry in _defaultCategories.entries) {
        final type = entry.key;

        for (final name in entry.value) {
          await txn.insert('categories', {
            'user_id': userId,
            'name': name,
            'type': type,
            'is_default': 1,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    });
  }

  Future<List<CategoryModel>> getCategories() async {
    await seedDefaultCategories();

    final db = await _appDatabase.database;

    final result = await db.query(
      'categories',
      where: 'user_id = ?',
      whereArgs: [_userId],
      orderBy: 'type ASC, name ASC',
    );

    return result.map(CategoryModel.fromMap).toList();
  }

  Future<List<CategoryModel>> getCategoriesByType(String type) async {
    await seedDefaultCategories();

    final db = await _appDatabase.database;

    final result = await db.query(
      'categories',
      where: 'user_id = ? AND type = ?',
      whereArgs: [_userId, type],
      orderBy: 'name ASC',
    );

    return result.map(CategoryModel.fromMap).toList();
  }

  Future<void> addCategory(CategoryModel category) async {
    if (category.name.trim().isEmpty) {
      throw Exception('Category name cannot be empty.');
    }

    final db = await _appDatabase.database;

    await db.insert('categories', {
      'user_id': _userId,
      'name': category.name.trim(),
      'type': category.type,
      'is_default': 0,
    });
  }

  Future<void> updateCategory(CategoryModel category) async {
    if (category.id == null) {
      throw Exception('Category ID is required.');
    }

    if (category.name.trim().isEmpty) {
      throw Exception('Category name cannot be empty.');
    }

    final db = await _appDatabase.database;

    final updatedRows = await db.update(
      'categories',
      {'name': category.name.trim()},
      where: 'id = ? AND user_id = ? AND is_default = 0',
      whereArgs: [category.id, _userId],
    );

    if (updatedRows == 0) {
      throw Exception('Category not found or cannot be edited.');
    }
  }

  Future<void> deleteCategory(int id) async {
    final db = await _appDatabase.database;

    final deletedRows = await db.delete(
      'categories',
      where: 'id = ? AND user_id = ? AND is_default = 0',
      whereArgs: [id, _userId],
    );

    if (deletedRows == 0) {
      throw Exception('Category not found or cannot be deleted.');
    }
  }
}
