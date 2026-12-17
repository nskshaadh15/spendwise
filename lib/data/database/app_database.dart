import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'spendwise.db');

    return openDatabase(
      path,
      version: 5,

      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE financial_transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id TEXT,
            title TEXT NOT NULL,
            amount REAL NOT NULL,
            type TEXT NOT NULL,
            category TEXT NOT NULL,
            date TEXT NOT NULL,
            note TEXT,
            remote_id TEXT,
            sync_status TEXT NOT NULL DEFAULT 'pending',
            is_deleted INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE UNIQUE INDEX unique_transaction_remote_id
          ON financial_transactions(remote_id)
        ''');

        await _createCategoriesTable(db);
        await _createBudgetsTable(db);
      },

      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createCategoriesTable(db);
        }

        if (oldVersion < 3) {
          await _createBudgetsTable(db);
        }

        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE financial_transactions ADD COLUMN user_id TEXT',
          );

          await db.execute('''
            CREATE TABLE categories_new (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              user_id TEXT,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              is_default INTEGER NOT NULL DEFAULT 0,
              UNIQUE(user_id, name, type)
            )
          ''');

          await db.execute('''
            INSERT INTO categories_new (id, user_id, name, type, is_default)
            SELECT id, NULL, name, type, is_default
            FROM categories
          ''');

          await db.execute('DROP TABLE categories');

          await db.execute('ALTER TABLE categories_new RENAME TO categories');

          await db.execute('ALTER TABLE budgets ADD COLUMN user_id TEXT');

          await db.execute('DROP INDEX IF EXISTS unique_monthly_budget');

          await db.execute('''
            CREATE UNIQUE INDEX unique_monthly_budget
            ON budgets (
              user_id,
              IFNULL(category, '__overall__'),
              month,
              year
            )
          ''');
        }

        if (oldVersion < 5) {
          await db.execute(
            'ALTER TABLE financial_transactions ADD COLUMN remote_id TEXT',
          );

          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'pending'
          ''');

          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0
          ''');

          // Do not automatically assign old records to an account.
          await db.execute('''
            UPDATE financial_transactions
            SET sync_status = CASE
              WHEN user_id IS NULL THEN 'local_only'
              ELSE 'pending'
            END
          ''');

          await db.execute('''
            CREATE UNIQUE INDEX unique_transaction_remote_id
            ON financial_transactions(remote_id)
          ''');
        }
      },
    );
  }

  Future<void> _createCategoriesTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id TEXT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        UNIQUE(user_id, name, type)
      )
    ''');
  }

  Future<void> _createBudgetsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT,
        amount REAL NOT NULL CHECK(amount > 0),
        month INTEGER NOT NULL CHECK(month BETWEEN 1 AND 12),
        year INTEGER NOT NULL,
        user_id TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX unique_monthly_budget
      ON budgets (
        user_id,
        IFNULL(category, '__overall__'),
        month,
        year
      )
    ''');
  }
}
