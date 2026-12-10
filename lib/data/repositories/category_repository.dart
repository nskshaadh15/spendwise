import '../database/app_database.dart';
import '../models/category_model.dart';

class CategoryRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;

  Future<List<CategoryModel>> getCategories() async {
    final db = await _appDatabase.database;

    final result = await db.query('categories', orderBy: 'type ASC, name ASC');

    return result.map((map) => CategoryModel.fromMap(map)).toList();
  }

  Future<List<CategoryModel>> getCategoriesByType(String type) async {
    final db = await _appDatabase.database;

    final result = await db.query(
      'categories',
      where: 'type = ?',
      whereArgs: [type],
      orderBy: 'name ASC',
    );

    return result.map((map) => CategoryModel.fromMap(map)).toList();
  }

  Future<void> addCategory(CategoryModel category) async {
    if (category.name.trim().isEmpty) {
      throw Exception('Category name cannot be empty.');
    }

    final db = await _appDatabase.database;

    await db.insert('categories', {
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
      where: 'id = ? AND is_default = 0',
      whereArgs: [category.id],
    );

    if (updatedRows == 0) {
      throw Exception('Category not found or cannot be edited.');
    }
  }

  Future<void> deleteCategory(int id) async {
    final db = await _appDatabase.database;

    final deletedRows = await db.delete(
      'categories',
      where: 'id = ? AND is_default = 0',
      whereArgs: [id],
    );

    if (deletedRows == 0) {
      throw Exception('Category not found or cannot be deleted.');
    }
  }
}
