class CategoryModel {
  final int? id;
  final String? userId;
  final String name;
  final String type;
  final bool isDefault;

  const CategoryModel({
    this.id,
    this.userId,
    required this.name,
    required this.type,
    this.isDefault = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'type': type,
      'is_default': isDefault ? 1 : 0,
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'] as int?,
      userId: map['user_id'] as String?,
      name: map['name'] as String,
      type: map['type'] as String,
      isDefault: map['is_default'] == 1,
    );
  }
}
