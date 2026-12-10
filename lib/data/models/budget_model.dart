class BudgetModel {
  final int? id;
  final String? category;
  final double amount;
  final int month;
  final int year;

  const BudgetModel({
    this.id,
    this.category,
    required this.amount,
    required this.month,
    required this.year,
  });

  bool get isOverall => category == null;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category': category,
      'amount': amount,
      'month': month,
      'year': year,
    };
  }

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    return BudgetModel(
      id: map['id'] as int?,
      category: map['category'] as String?,
      amount: (map['amount'] as num).toDouble(),
      month: map['month'] as int,
      year: map['year'] as int,
    );
  }
}
