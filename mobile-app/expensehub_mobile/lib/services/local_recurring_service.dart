import 'package:uuid/uuid.dart';

import '../models/recurring_transaction.dart';
import 'local_database_service.dart';

class LocalRecurringService {
  final LocalDatabaseService _dbService = LocalDatabaseService.instance;
  final Uuid _uuid = const Uuid();

  Future<void> replaceAllRecurring(
    String userId,
    List<RecurringTransaction> serverTransactions,
  ) async {
    final db = await _dbService.database;

    await db.delete(
      'recurring_transactions',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    for (final t in serverTransactions) {
      await db.insert('recurring_transactions', {
        'id': t.id,
        'user_id': userId,
        'title': t.title,
        'amount': t.amount,
        'type': t.type,
        'category': t.category,
        'category_id': t.categoryId,
        'description': t.description,
        'frequency': t.frequency,
        'start_date': t.startDate.toIso8601String(),
        'next_due_date': t.nextDueDate.toIso8601String(),
        'active': t.active ? 1 : 0,
        'sync_status': 'synced',
      });
    }
  }

  Future<String> addRecurring({
    required String userId,
    required RecurringTransaction transaction,
  }) async {
    final db = await _dbService.database;
    final id = _uuid.v4();

    await db.insert('recurring_transactions', {
      'id': id,
      'user_id': userId,
      'title': transaction.title,
      'amount': transaction.amount,
      'type': transaction.type,
      'category': transaction.category,
      'category_id': transaction.categoryId,
      'description': transaction.description,
      'frequency': transaction.frequency,
      'start_date': transaction.startDate.toIso8601String(),
      'next_due_date': transaction.nextDueDate.toIso8601String(),
      'active': transaction.active ? 1 : 0,
      'sync_status': 'pending',
    });

    return id;
  }

  Future<List<RecurringTransaction>> getRecurringTransactions(
    String userId,
  ) async {
    final db = await _dbService.database;

    final rows = await db.query(
      'recurring_transactions',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: [userId, 'pending_delete'],
      orderBy: 'next_due_date ASC',
    );

    return rows.map((row) => RecurringTransaction(
      id: row['id'] as String,
      title: row['title'] as String? ?? '',
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      type: row['type'] as String? ?? 'EXPENSE',
      category: row['category'] as String? ?? 'Other',
      categoryId: row['category_id'] as String?,
      description: row['description'] as String?,
      frequency: row['frequency'] as String? ?? 'MONTHLY',
      startDate: DateTime.parse(row['start_date'] as String),
      nextDueDate: DateTime.parse(row['next_due_date'] as String),
      active: (row['active'] as int? ?? 1) == 1,
      createdAt: row['start_date'] != null
          ? DateTime.parse(row['start_date'] as String)
          : null,
    )).toList();
  }

  Future<void> markPendingDelete(String id) async {
    final db = await _dbService.database;
    await db.update(
      'recurring_transactions',
      {'sync_status': 'pending_delete'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> toggleActive(String id, bool active) async {
    final db = await _dbService.database;
    await db.update(
      'recurring_transactions',
      {'active': active ? 1 : 0, 'sync_status': 'pending_update'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, dynamic>>> getPendingAdd() async {
    final db = await _dbService.database;
    return await db.query(
      'recurring_transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
  }

  Future<List<Map<String, dynamic>>> getPendingDeletes() async {
    final db = await _dbService.database;
    return await db.query(
      'recurring_transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending_delete'],
    );
  }

  Future<List<Map<String, dynamic>>> getPendingUpdates() async {
    final db = await _dbService.database;
    return await db.query(
      'recurring_transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending_update'],
    );
  }

  Future<void> markSynced(String id) async {
    final db = await _dbService.database;
    await db.update(
      'recurring_transactions',
      {'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteLocal(String id) async {
    final db = await _dbService.database;
    await db.delete(
      'recurring_transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}