import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/sync_events.dart';
import '../../../data/models/category_model.dart';
import '../../../data/repositories/category_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository();
});

final categoriesProvider =
    AsyncNotifierProvider<CategoriesNotifier, List<CategoryModel>>(
      CategoriesNotifier.new,
    );

class CategoriesNotifier extends AsyncNotifier<List<CategoryModel>> {
  StreamSubscription<void>? _syncSubscription;

  @override
  Future<List<CategoryModel>> build() async {
    final repository = ref.read(categoryRepositoryProvider);

    // Listen for background synchronisation.
    _syncSubscription = SyncEvents.onSyncCompleted.listen((_) async {
      try {
        final categories = await repository.getCategories();
        state = AsyncData(categories);
      } catch (error) {
        // Preserve the existing state if refreshing fails.
      }
    });

    ref.onDispose(() {
      _syncSubscription?.cancel();
    });

    // Load locally stored categories.
    return repository.getCategories();
  }

  Future<void> refreshAndSync() async {
    final repository = ref.read(categoryRepositoryProvider);

    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      await repository.syncAll();
      return repository.getCategories();
    });
  }

  Future<void> addCategory(CategoryModel category) async {
    final repository = ref.read(categoryRepositoryProvider);

    await repository.addCategory(category);
    state = AsyncData(await repository.getCategories());
  }

  Future<void> updateCategory(CategoryModel category) async {
    final repository = ref.read(categoryRepositoryProvider);

    await repository.updateCategory(category);
    state = AsyncData(await repository.getCategories());
  }

  Future<void> deleteCategory(int id) async {
    final repository = ref.read(categoryRepositoryProvider);

    await repository.deleteCategory(id);
    state = AsyncData(await repository.getCategories());
  }
}
