import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/category_model.dart';
import '../viewmodels/category_provider.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<void> _showCategoryDialog(
    BuildContext context,
    WidgetRef ref, {
    CategoryModel? category,
  }) async {
    final nameController = TextEditingController(text: category?.name ?? '');

    String selectedType = category?.type ?? 'expense';

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(
                  category == null ? 'Add Category' : 'Edit Category',
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Category Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Category Type',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'expense',
                          child: Text('Expense'),
                        ),
                        DropdownMenuItem(
                          value: 'income',
                          child: Text('Income'),
                        ),
                      ],
                      onChanged: category == null
                          ? (value) {
                              if (value != null) {
                                setDialogState(() {
                                  selectedType = value;
                                });
                              }
                            }
                          : null,
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final name = nameController.text.trim();

                      if (name.isEmpty) return;

                      Navigator.pop(dialogContext, {
                        'name': name,
                        'type': selectedType,
                      });
                    },
                    child: Text(category == null ? 'Add' : 'Save'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (result == null || !context.mounted) return;

      final notifier = ref.read(categoriesProvider.notifier);

      if (category == null) {
        await notifier.addCategory(
          CategoryModel(name: result['name']!, type: result['type']!),
        );
      } else {
        await notifier.updateCategory(
          CategoryModel(
            id: category.id,
            name: result['name']!,
            type: category.type,
            isDefault: false,
          ),
        );
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            category == null
                ? 'Category added successfully.'
                : 'Category updated successfully.',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      nameController.dispose();
    }
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    CategoryModel category,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Category'),
        content: Text('Are you sure you want to delete "${category.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || category.id == null) return;

    try {
      await ref.read(categoriesProvider.notifier).deleteCategory(category.id!);

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Category deleted successfully.')),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Categories'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Synchronise categories',
            onPressed: () {
              ref.read(categoriesProvider.notifier).refreshAndSync();
            },
          ),
        ],
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(child: Text('Error: $error')),
        data: (categories) {
          final expenseCategories = categories
              .where((category) => category.type == 'expense')
              .toList();

          final incomeCategories = categories
              .where((category) => category.type == 'income')
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildCategorySection(
                context,
                ref,
                'Expense Categories',
                expenseCategories,
              ),
              const SizedBox(height: 24),
              _buildCategorySection(
                context,
                ref,
                'Income Categories',
                incomeCategories,
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCategoryDialog(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildCategorySection(
    BuildContext context,
    WidgetRef ref,
    String title,
    List<CategoryModel> categories,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (categories.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No categories available.'),
          ),
        ...categories.map((category) {
          return Card(
            child: ListTile(
              leading: Icon(
                category.type == 'income'
                    ? Icons.arrow_downward
                    : Icons.arrow_upward,
              ),
              title: Text(category.name),
              subtitle: Text(
                category.isDefault ? 'Default category' : 'Custom category',
              ),
              trailing: category.isDefault
                  ? const Icon(Icons.lock_outline)
                  : PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          _showCategoryDialog(context, ref, category: category);
                        } else if (value == 'delete') {
                          _deleteCategory(context, ref, category);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
            ),
          );
        }),
      ],
    );
  }
}
