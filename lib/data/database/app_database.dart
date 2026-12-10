import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'spendwise.db');

    return await openDatabase(
      path,
      version: 3,

      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE financial_transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            type TEXT NOT NULL,
            category TEXT NOT NULL,
            date TEXT NOT NULL,
            note TEXT
          )
        ''');

        await _createCategoriesTable(db);
        await _insertDefaultCategories(db);
        await _createBudgetsTable(db);
      },

      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createCategoriesTable(db);
          await _insertDefaultCategories(db);
        }

        if (oldVersion < 3) {
          await _createBudgetsTable(db);
        }
      },
    );
  }

  Future<void> _createCategoriesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        UNIQUE(name, type)
      )
    ''');
  }

  Future<void> _insertDefaultCategories(DatabaseExecutor db) async {
    final defaultCategories = [
      {'name': 'Food', 'type': 'expense'},
      {'name': 'Transport', 'type': 'expense'},
      {'name': 'Shopping', 'type': 'expense'},
      {'name': 'Bills', 'type': 'expense'},
      {'name': 'Entertainment', 'type': 'expense'},
      {'name': 'Health', 'type': 'expense'},
      {'name': 'Other', 'type': 'expense'},
      {'name': 'Salary', 'type': 'income'},
      {'name': 'Business', 'type': 'income'},
      {'name': 'Investment', 'type': 'income'},
      {'name': 'Other', 'type': 'income'},
    ];

    for (final category in defaultCategories) {
      await db.insert('categories', {
        'name': category['name'],
        'type': category['type'],
        'is_default': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _createBudgetsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT,
        amount REAL NOT NULL CHECK(amount > 0),
        month INTEGER NOT NULL CHECK(month BETWEEN 1 AND 12),
        year INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX unique_monthly_budget
      ON budgets (
        IFNULL(category, '__overall__'),
        month,
        year
      )
    ''');
  }
}
