import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';


class LocalDatabaseService {
  static final LocalDatabaseService instance = LocalDatabaseService._init();
  static Database? _database;


  LocalDatabaseService._init();


  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('expensehub.db');
    return _database!;
  }


  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);


    return await openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }


  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Drop and recreate transactions with the correct schema
      await db.execute('DROP TABLE IF EXISTS transactions');
      await db.execute('''
        CREATE TABLE transactions (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          amount REAL NOT NULL,
          category_id TEXT NOT NULL,
          description TEXT,
          date TEXT NOT NULL,
          type TEXT NOT NULL,
          recurring_transaction_id TEXT,
          sync_status TEXT NOT NULL DEFAULT 'pending',
          created_at TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 3) {
      // Add generic cache table for offline-first screens
      await db.execute('''
        CREATE TABLE IF NOT EXISTS cached_data (
          cache_key TEXT PRIMARY KEY,
          json_data TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
    }
  }


  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        sync_status TEXT NOT NULL DEFAULT 'synced'
      )
    ''');


    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        description TEXT,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        recurring_transaction_id TEXT,
        sync_status TEXT NOT NULL DEFAULT 'pending',
        created_at TEXT NOT NULL
      )
    ''');


    await db.execute('''
      CREATE TABLE recurring_transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        title TEXT,
        amount REAL,
        type TEXT,
        category TEXT,
        category_id TEXT,
        description TEXT,
        frequency TEXT,
        start_date TEXT,
        next_due_date TEXT,
        active INTEGER NOT NULL DEFAULT 1,
        sync_status TEXT NOT NULL DEFAULT 'pending'
      )
    ''');


    await db.execute('''
      CREATE TABLE user_profile (
        user_id TEXT PRIMARY KEY,
        name TEXT,
        email TEXT,
        monthly_budget REAL,
        sync_status TEXT NOT NULL DEFAULT 'synced'
      )
    ''');


    await db.execute('''
      CREATE TABLE cached_data (
        cache_key TEXT PRIMARY KEY,
        json_data TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }


  Future<int> addCategory({
    required String id,
    required String name,
    required String type,
    String syncStatus = 'pending',
  }) async {
    final db = await database;
    return await db.insert('categories', {
      'id': id,
      'name': name,
      'type': type,
      'sync_status': syncStatus,
    });
  }


  Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await database;
    return await db.query('categories');
  }


  Future<void> clearAndSaveCategories(
    List<Map<String, dynamic>> categories,
  ) async {
    final db = await database;
    await db.delete('categories');
    for (final category in categories) {
      await db.insert('categories', {
        'id': category['id'],
        'name': category['name'],
        'type': category['type'],
        'sync_status': 'synced',
      });
    }
  }


  Future close() async {
    final db = await database;
    db.close();
  }
}