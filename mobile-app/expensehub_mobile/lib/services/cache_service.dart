import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'local_database_service.dart';

class CacheService {
  final LocalDatabaseService _dbService = LocalDatabaseService.instance;

  // Save any server response as JSON under a key
  Future<void> saveCache(String key, dynamic data) async {
    final db = await _dbService.database;
    await db.insert(
      'cached_data',
      {
        'cache_key': key,
        'json_data': jsonEncode(data),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Read cached data as a List (for lists of items)
  Future<List<dynamic>> getCachedList(String key) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'cached_data',
      where: 'cache_key = ?',
      whereArgs: [key],
    );

    if (rows.isEmpty) return [];

    return jsonDecode(rows.first['json_data'] as String) as List<dynamic>;
  }

  // Read cached data as a Map (for single objects like profile)
  Future<Map<String, dynamic>?> getCachedMap(String key) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'cached_data',
      where: 'cache_key = ?',
      whereArgs: [key],
    );

    if (rows.isEmpty) return null;

    return jsonDecode(rows.first['json_data'] as String)
        as Map<String, dynamic>;
  }

  // Clear a specific cache entry
  Future<void> clearCache(String key) async {
    final db = await _dbService.database;
    await db.delete(
      'cached_data',
      where: 'cache_key = ?',
      whereArgs: [key],
    );
  }
}