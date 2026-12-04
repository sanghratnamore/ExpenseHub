import 'package:uuid/uuid.dart';

import 'local_database_service.dart';

class LocalCategoryService {
  final LocalDatabaseService _dbService = LocalDatabaseService.instance;
  final Uuid _uuid = const Uuid();

  // Add a new category locally (used when offline)
  Future<String> addCategory({
    required String userId,
    required String name,
    required String type,
  }) async {
    final db = await _dbService.database;

    final id = _uuid.v4();

    await db.insert('categories', {
      'id': id,
      'name': name,
      'type': type,
      'sync_status': 'pending',
    });

    return id;
  }

  // Get all categories from local DB
  Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await _dbService.database;

    return await db.query('categories');
  }

  // Get categories filtered by type (EXPENSE or INCOME)
  Future<List<Map<String, dynamic>>> getCategoriesByType(String type) async {
    final db = await _dbService.database;

    return await db.query('categories', where: 'type = ?', whereArgs: [type]);
  }

  // Cache categories fetched from server (marks them as synced)
  Future<void> cacheCategories(List<Map<String, dynamic>> categories) async {
    final db = await _dbService.database;

    // Clear old cache first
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

  Future<List<Map<String, dynamic>>> getPendingCategories() async {
    final db = await _dbService.database;

    return await db.query(
      'categories',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
  }

  // Replace all local categories with server data (initial sync)
  Future<void> replaceAllCategories(
    List<Map<String, dynamic>> serverCategories,
  ) async {
    final db = await _dbService.database;

    await db.delete('categories');

    for (final c in serverCategories) {
      await db.insert('categories', {
        'id': c['id'],
        'name': c['name'],
        'type': c['type'],
        'sync_status': 'synced',
      });
    }
  }

  // Mark a category as synced after server upload
  Future<void> markSynced(String id) async {
    final db = await _dbService.database;

    await db.update(
      'categories',
      {'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Delete a category locally
  Future<void> deleteCategory(String id) async {
    final db = await _dbService.database;

    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // Get categories excluding locally-deleted ones
  Future<List<Map<String, dynamic>>> getActiveCategories() async {
    final db = await _dbService.database;
    return await db.query(
      'categories',
      where: 'sync_status != ?',
      whereArgs: ['pending_delete'],
    );
  }

  // Get active categories filtered by type
  Future<List<Map<String, dynamic>>> getActiveCategoriesByType(
    String type,
  ) async {
    final db = await _dbService.database;
    return await db.query(
      'categories',
      where: 'type = ? AND sync_status != ?',
      whereArgs: [type, 'pending_delete'],
    );
  }

  // Mark a category as locally deleted (syncs later)
  Future<void> markPendingDelete(String id) async {
    final db = await _dbService.database;
    await db.update(
      'categories',
      {'sync_status': 'pending_delete'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
