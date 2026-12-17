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
      version: 8,

      // Create a new database.
      onCreate: (db, version) async {
        // Transactions table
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

        // Categories table
        await _createCategoriesTable(db);

        // Add category sync fields
        await _addCategorySyncColumns(db);

        // Budgets table
        await _createBudgetsTable(db);

        // Add budget sync fields
        await _addBudgetSyncColumns(db);
      },

      // Upgrade an existing database.
      onUpgrade: (db, oldVersion, newVersion) async {
        // Version 2: Create categories table
        if (oldVersion < 2) {
          await _createCategoriesTable(db);
        }

        // Version 3: Create budgets table
        if (oldVersion < 3) {
          await _createBudgetsTable(db);
        }

        // Version 4: Add user ownership
        if (oldVersion < 4) {
          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN user_id TEXT
          ''');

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
            INSERT INTO categories_new
              (id, user_id, name, type, is_default)
            SELECT id, NULL, name, type, is_default
            FROM categories
          ''');

          await db.execute('DROP TABLE categories');

          await db.execute('''
            ALTER TABLE categories_new
            RENAME TO categories
          ''');

          await db.execute('''
            ALTER TABLE budgets
            ADD COLUMN user_id TEXT
          ''');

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

        // Version 5: Add transaction sync fields
        if (oldVersion < 5) {
          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN remote_id TEXT
          ''');

          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'pending'
          ''');

          await db.execute('''
            ALTER TABLE financial_transactions
            ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0
          ''');

          // Keep existing transactions local-only.
          await db.execute('''
            UPDATE financial_transactions
            SET sync_status = 'local_only'
          ''');

          await db.execute('''
            CREATE UNIQUE INDEX unique_transaction_remote_id
            ON financial_transactions(remote_id)
          ''');
        }

        // Version 6: Preserve old local transactions.
        if (oldVersion < 6) {
          await db.execute('''
            UPDATE financial_transactions
            SET sync_status = 'local_only'
            WHERE remote_id IS NULL
          ''');
        }

        // Version 7: Add budget sync fields.
        if (oldVersion < 7) {
          await _addBudgetSyncColumns(db);
        }

        // Version 8: Add category sync fields.
        if (oldVersion < 8) {
          await _addCategorySyncColumns(db);
        }
      },
    );
  }

  // Create categories table.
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

  // Create budgets table.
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

  // Add cloud-sync fields to budgets.
  Future<void> _addBudgetSyncColumns(DatabaseExecutor db) async {
    await db.execute('''
      ALTER TABLE budgets
      ADD COLUMN remote_id TEXT
    ''');

    await db.execute('''
      ALTER TABLE budgets
      ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'local_only'
    ''');

    await db.execute('''
      ALTER TABLE budgets
      ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX unique_budget_remote_id
      ON budgets(remote_id)
    ''');
  }

  // Add cloud-sync fields to categories.
  Future<void> _addCategorySyncColumns(DatabaseExecutor db) async {
    await db.execute('''
      ALTER TABLE categories
      ADD COLUMN remote_id TEXT
    ''');

    await db.execute('''
      ALTER TABLE categories
      ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'local_only'
    ''');

    await db.execute('''
      ALTER TABLE categories
      ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX unique_category_remote_id
      ON categories(remote_id)
    ''');
  }
}
