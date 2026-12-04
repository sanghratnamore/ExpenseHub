import 'package:uuid/uuid.dart';

import '../models/expense.dart';
import 'local_category_service.dart';
import 'local_database_service.dart';

class LocalTransactionService {
  final LocalDatabaseService _dbService = LocalDatabaseService.instance;
  final Uuid _uuid = const Uuid();
  final LocalCategoryService _categoryService = LocalCategoryService();

  Future<void> markPendingDelete(String id) async {
    final db = await _dbService.database;
    await db.update(
      'transactions',
      {'sync_status': 'pending_delete'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateTransactionLocally({
    required String id,
    required double amount,
    required String categoryId,
    required String description,
    required String date,
    required String type,
  }) async {
    final db = await _dbService.database;
    await db.update(
      'transactions',
      {
        'amount': amount,
        'category_id': categoryId,
        'description': description,
        'date': date,
        'type': type,
        'sync_status': 'pending_update',
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Returns Expense models with category names joined from local DB.
  /// Works fully offline.
  Future<List<Expense>> getExpensesWithCategories(String userId) async {
    final rows = await getTransactions(userId);
    final categoryRows = await _categoryService.getCategories();

    final categoryNames = <String, String>{};
    for (final c in categoryRows) {
      categoryNames[c['id'] as String] = c['name'] as String;
    }

    return rows.map((row) {
      final categoryId = row['category_id'] as String?;
      return Expense(
        id: row['id'] as String,
        type: row['type'] as String,
        amount: (row['amount'] as num).toDouble(),
        description: row['description'] as String? ?? '',
        date: row['date'] as String,
        categoryId: categoryId,
        category: categoryId != null ? categoryNames[categoryId] : null,
        createdAt: row['created_at'] as String?,
      );
    }).toList();
  }

  Future<void> replaceAllTransactions(
    String userId,
    List<Map<String, dynamic>> serverTransactions,
  ) async {
    final db = await _dbService.database;

    await db.delete('transactions', where: 'user_id = ?', whereArgs: [userId]);

    for (final t in serverTransactions) {
      String? categoryId;
      final categoryValue = t['category'];

      if (categoryValue is Map<String, dynamic>) {
        categoryId = categoryValue['id']?.toString();
      } else if (categoryValue is String) {
        categoryId = categoryValue;
      } else {
        categoryId =
            t['categoryId']?.toString() ?? t['category_id']?.toString();
      }

      await db.insert('transactions', {
        'id': t['id'].toString(),
        'user_id': t['userId']?.toString() ?? userId,
        'amount': t['amount'],
        'category_id': categoryId,
        'description': t['description']?.toString() ?? '',
        'date': t['date'].toString(),
        'type': t['type'].toString(),
        'recurring_transaction_id': t['recurringTransactionId']?.toString(),
        'sync_status': 'synced',
        'created_at':
            t['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
      });
    }
  }

  Future<String> addTransaction({
    required String userId,
    required double amount,
    required String categoryId,
    required String note,
    required String date,
    required String type,
  }) async {
    final db = await _dbService.database;

    final id = _uuid.v4();

    await db.insert('transactions', {
      'id': id,
      'user_id': userId,
      'amount': amount,
      'category_id': categoryId,
      'description': note,
      'date': date,
      'type': type,
      'sync_status': 'pending',
      'created_at': DateTime.now().toIso8601String(),
    });

    return id;
  }

  Future<List<Map<String, dynamic>>> getTransactions(String userId) async {
    final db = await _dbService.database;

    return await db.query(
      'transactions',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: [userId, 'pending_delete'],
      orderBy: 'date DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getPendingTransactions() async {
    final db = await _dbService.database;

    return await db.query(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
  }

  Future<void> markSynced(String id) async {
    final db = await _dbService.database;

    await db.update(
      'transactions',
      {'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}