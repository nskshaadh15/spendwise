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
  // Default categories are never uploaded to Supabase.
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

  // Add a custom category locally, then attempt cloud sync.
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

    if (!['income', 'expense'].contains(category.type)) {
      throw Exception('Invalid category type.');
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
      {'name': name, 'type': category.type, 'sync_status': newStatus},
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

    // Mark for deletion and retain the local row until confirmed.
    await db.update(
      'categories',
      {'is_deleted': 1, 'sync_status': 'pending_delete'},
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );

    await syncPendingChanges();
  }

  // Upload pending custom category changes.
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

    debugPrint('========== CATEGORY UPLOAD ==========');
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
          final response = await _supabase
              .from('categories')
              .update({'is_deleted': true})
              .eq('id', remoteId)
              .eq('user_id', userId)
              .eq('is_default', false)
              .select('id');

          if (response.isEmpty) {
            debugPrint('Category deletion not confirmed: $remoteId');
            continue;
          }

          await db.update(
            'categories',
            {'sync_status': 'synced'},
            where: 'id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );

          debugPrint('Category soft deletion synced: $remoteId');
          continue;
        }

        final payload = {
          'id': remoteId,
          'user_id': userId,
          'name': record['name'],
          'type': record['type'],
          'is_default': false,
          'is_deleted': false,
        };

        await _supabase.from('categories').upsert(payload, onConflict: 'id');

        await db.update(
          'categories',
          {'sync_status': 'synced'},
          where: 'id = ? AND user_id = ?',
          whereArgs: [localId, userId],
        );

        debugPrint('Category upload successful: $remoteId');
      } catch (error, stackTrace) {
        debugPrint('CATEGORY UPLOAD FAILED: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    debugPrint('Category upload finished.');
    debugPrint('=====================================');
  }

  // Download custom categories from Supabase.
  Future<void> downloadCloudCategories() async {
    final db = await _appDatabase.database;
    final userId = _userId;

    try {
      final cloudCategories = await _supabase
          .from('categories')
          .select()
          .eq('user_id', userId)
          .eq('is_default', false);

      debugPrint('Cloud custom categories found: ${cloudCategories.length}');

      for (final cloud in cloudCategories) {
        final remoteId = cloud['id'] as String;
        final isDeleted = cloud['is_deleted'] == true;

        final localRecords = await db.query(
          'categories',
          where: 'remote_id = ? AND user_id = ?',
          whereArgs: [remoteId, userId],
          limit: 1,
        );

        if (localRecords.isNotEmpty) {
          final local = localRecords.first;
          final localId = local['id'] as int;
          final localStatus = local['sync_status'] as String?;

          // Preserve local changes waiting to upload.
          if (localStatus == 'pending' || localStatus == 'pending_delete') {
            continue;
          }

          if (isDeleted) {
            await db.update(
              'categories',
              {'is_deleted': 1, 'sync_status': 'synced'},
              where: 'id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );

            debugPrint('Local category deletion applied: $remoteId');
          } else {
            await db.update(
              'categories',
              {
                'name': cloud['name'],
                'type': cloud['type'],
                'is_default': 0,
                'is_deleted': 0,
                'sync_status': 'synced',
              },
              where: 'id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );

            debugPrint('Local category updated: $remoteId');
          }

          continue;
        }

        if (isDeleted) continue;

        // Check for an existing custom category with the same name and type.
        final matchingLocal = await db.query(
          'categories',
          where: '''
            user_id = ?
            AND name = ?
            AND type = ?
            AND is_default = 0
            AND is_deleted = 0
          ''',
          whereArgs: [userId, cloud['name'], cloud['type']],
          limit: 1,
        );

        if (matchingLocal.isNotEmpty) {
          final local = matchingLocal.first;
          final localStatus = local['sync_status'] as String?;

          // Link an identical local-only category to its cloud record.
          // Do not overwrite pending local changes.
          if (localStatus == 'local_only') {
            await db.update(
              'categories',
              {'remote_id': remoteId, 'sync_status': 'synced'},
              where: 'id = ? AND user_id = ?',
              whereArgs: [local['id'], userId],
            );
          }

          continue;
        }

        await db.insert('categories', {
          'user_id': userId,
          'name': cloud['name'],
          'type': cloud['type'],
          'is_default': 0,
          'remote_id': remoteId,
          'sync_status': 'synced',
          'is_deleted': 0,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);

        debugPrint('New cloud category downloaded: $remoteId');
      }

      debugPrint('Cloud category download finished.');
    } catch (error, stackTrace) {
      debugPrint('CATEGORY DOWNLOAD FAILED: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // Complete two-way category synchronisation.
  Future<void> syncAll() async {
    await syncPendingChanges();
    await downloadCloudCategories();
  }
}
