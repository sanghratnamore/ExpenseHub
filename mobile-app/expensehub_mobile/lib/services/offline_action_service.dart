import 'dart:convert';

import 'cache_service.dart';
import 'group_service.dart';

class OfflineActionService {
  static bool _isProcessingQueue = false;
  final CacheService _cacheService = CacheService();
  final GroupService _groupService = GroupService();

  static const _queueKey = 'pending_actions';

  Future<void> queueAction(String type, Map<String, dynamic> payload) async {
    final queue = await _getQueue();
    queue.add({
      'type': type,
      'payload': payload,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _cacheService.saveCache(_queueKey, queue);
  }

  Future<List<Map<String, dynamic>>> _getQueue() async {
    final cached = await _cacheService.getCachedList(_queueKey);
    return cached.cast<Map<String, dynamic>>();
  }

  Future<void> processQueue() async {
    if (_isProcessingQueue) return;

    _isProcessingQueue = true;

    try {
      final queue = await _getQueue();
      if (queue.isEmpty) return;

      final remaining = <Map<String, dynamic>>[];

      for (final action in queue) {
        try {
          await _executeAction(action);
        } catch (_) {
          remaining.add(action);
        }
      }

      await _cacheService.saveCache(_queueKey, remaining);
    } finally {
      _isProcessingQueue = false;
    }
  }

  Future<int> getPendingCount() async {
    final queue = await _getQueue();
    return queue.length;
  }

  Future<void> _refreshGroupExpensesCache(String groupId) async {
    try {
      final expenses = await _groupService.getGroupExpenses(groupId);

      await _cacheService.saveCache(
        'group_expenses_$groupId',
        expenses.map((expense) => expense.toJson()).toList(),
      );
    } catch (_) {
      // Keep existing cache if refresh fails
    }
  }

  Future<void> cancelPendingAction(String type, String localId) async {
    final queue = await _getQueue();

    final remaining = queue.where((action) {
      final actionType = action['type'];
      final payload = action['payload'] as Map<String, dynamic>? ?? {};

      return !(actionType == type && payload['localId'] == localId);
    }).toList();

    await _cacheService.saveCache(_queueKey, remaining);
  }

  Future<void> _executeAction(Map<String, dynamic> action) async {
    final type = action['type'] as String;
    final payload = action['payload'] as Map<String, dynamic>;

    if (type == 'record_settlement') {
      await _groupService.recordSettlement(
        groupId: payload['groupId'],
        paidBy: payload['paidBy'],
        paidTo: payload['paidTo'],
        amount: (payload['amount'] as num).toDouble(),
        settlementDate: payload['settlementDate'],
        addToPersonalFinance: payload['addToPersonalFinance'] ?? false,
      );
    }

    if (type == 'delete_group_expense') {
      await _groupService.deleteGroupExpense(
        groupId: payload['groupId'],
        expenseId: payload['expenseId'],
      );
    }

    if (type == 'add_group_expense') {
      await _groupService.addGroupExpense(
        groupId: payload['groupId'],
        description: payload['description'],
        amount: (payload['amount'] as num).toDouble(),
        expenseDate: payload['expenseDate'],
        paidBy: payload['paidBy'],
        categoryId: payload['categoryId'],
        memberIds: (payload['memberIds'] as List).cast<String>(),
      );

      await _refreshGroupExpensesCache(payload['groupId']);
    }
  }
}
