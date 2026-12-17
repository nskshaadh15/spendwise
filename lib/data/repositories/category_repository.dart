import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../models/category_model.dart';

class CategoryRepository {
  final AppDatabase _appDatabase = AppDatabase.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  static const Uuid _uuid = Uuid();

  String get _userId {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('No authenticated user found.');
    }

    return userId;
  }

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

  // Seed default categories locally.
  // Default categories are not uploaded to Supabase.
  Future<void> seedDefaultCategories() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    await db.transaction((txn) async {
      for (final entry in _defaultCategories.entries) {
        for (final name in entry.value) {
          await txn.insert('categories', {
            'user_id': userId,
            'name': name,
            'type': entry.key,
            'is_default': 1,
            'sync_status': 'local_only',
            'is_deleted': 0,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    });
  }

  // Get all categories.
  Future<List<CategoryModel>> getCategories() async {
    await seedDefaultCategories();

    final db = await _appDatabase.database;

    final result = await db.query(
      'categories',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [_userId],
      orderBy: 'type ASC, name ASC',
    );

    return result.map(CategoryModel.fromMap).toList();
  }

  // Get categories by type.
  Future<List<CategoryModel>> getCategoriesByType(String type) async {
    await seedDefaultCategories();

    final db = await _appDatabase.database;

    final result = await db.query(
      'categories',
      where: 'user_id = ? AND type = ? AND is_deleted = 0',
      whereArgs: [_userId, type],
      orderBy: 'name ASC',
    );

    return result.map(CategoryModel.fromMap).toList();
  }

  // Add a category locally, then sync to Supabase.
  Future<void> addCategory(CategoryModel category) async {
    final name = category.name.trim();

    if (name.isEmpty) {
      throw Exception('Category name cannot be empty.');
    }

    if (!['income', 'expense'].contains(category.type)) {
      throw Exception('Invalid category type.');
    }

    final db = await _appDatabase.database;
    final userId = _userId;

    await db.insert('categories', {
      'user_id': userId,
      'name': name,
      'type': category.type,
      'is_default': 0,
      'remote_id': _uuid.v4(),
      'sync_status': 'pending',
      'is_deleted': 0,
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    await syncPendingChanges();
  }

  // Update a custom category locally, then sync.
  Future<void> updateCategory(CategoryModel category) async {
    if (category.id == null) {
      throw Exception('Category ID is required.');
    }

    final name = category.name.trim();

    if (name.isEmpty) {
      throw Exception('Category name cannot be empty.');
    }

    final db = await _appDatabase.database;
    final userId = _userId;

    final existing = await db.query(
      'categories',
      columns: ['remote_id', 'sync_status'],
      where: '''
        id = ?
        AND user_id = ?
        AND is_default = 0
        AND is_deleted = 0
      ''',
      whereArgs: [category.id, userId],
      limit: 1,
    );

    if (existing.isEmpty) {
      throw Exception('Category not found or cannot be edited.');
    }

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final oldStatus = record['sync_status'] as String?;

    final newStatus = remoteId == null || oldStatus == 'local_only'
        ? 'local_only'
        : 'pending';

    final updatedRows = await db.update(
      'categories',
      {'name': name, 'sync_status': newStatus},
      where: 'id = ? AND user_id = ?',
      whereArgs: [category.id, userId],
    );

    if (updatedRows == 0) {
      throw Exception('Category update failed.');
    }

    if (newStatus == 'pending') {
      await syncPendingChanges();
    }
  }

  // Delete a custom category.
  Future<void> deleteCategory(int id) async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final existing = await db.query(
      'categories',
      columns: ['remote_id', 'sync_status'],
      where: '''
        id = ?
        AND user_id = ?
        AND is_default = 0
        AND is_deleted = 0
      ''',
      whereArgs: [id, userId],
      limit: 1,
    );

    if (existing.isEmpty) {
      throw Exception('Category not found or cannot be deleted.');
    }

    final record = existing.first;
    final remoteId = record['remote_id'] as String?;
    final status = record['sync_status'] as String?;

    // Local-only category: no cloud record exists.
    if (remoteId == null || status == 'local_only') {
      await db.delete(
        'categories',
        where: 'id = ? AND user_id = ?',
        whereArgs: [id, userId],
      );
      return;
    }

    // Keep the row until cloud deletion succeeds.
    await db.update(
      'categories',
      {'is_deleted': 1, 'sync_status': 'pending_delete'},
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );

    await syncPendingChanges();
  }

  // Upload pending custom category changes to Supabase.
  Future<void> syncPendingChanges() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    final pendingRecords = await db.query(
      'categories',
      where: '''
        user_id = ?
        AND is_default = 0
        AND sync_status IN ('pending', 'pending_delete')
      ''',
      whereArgs: [userId],
    );

    debugPrint('========== CATEGORY SYNC ==========');
    debugPrint('Pending categories: ${pendingRecords.length}');

    for (final record in pendingRecords) {
      final localId = record['id'] as int;
      final remoteId = record['remote_id'] as String?;
      final status = record['sync_status'] as String;

      if (remoteId == null) {
        debugPrint('Skipping category $localId: missing remote ID.');
        continue;
      }

      try {
        if (status == 'pending_delete') {
          await _supabase
              .from('categories')
              .delete()
              .eq('id', remoteId)
              .eq('user_id', userId);

          await db.delete(
            'categories',
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Category cloud deletion successful: $remoteId');
          continue;
        }

        final payload = {
          'id': remoteId,
          'user_id': userId,
          'name': record['name'],
          'type': record['type'],
          'is_default': false,
        };

        await _supabase.from('categories').upsert(payload, onConflict: 'id');

        await db.update(
          'categories',
          {'sync_status': 'synced'},
          where: 'id = ? AND user_id = ?',
          whereArgs: [localId, userId],
        );

        debugPrint('Category cloud upload successful: $remoteId');
      } catch (error, stackTrace) {
        debugPrint('CATEGORY SYNC FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Category sync finished.');
    debugPrint('===================================');
  }
}
