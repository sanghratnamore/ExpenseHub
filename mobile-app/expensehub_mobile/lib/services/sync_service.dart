import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:expensehub_mobile/services/preload_service.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'dart:convert';

import 'local_category_service.dart';
import 'auth_service.dart';
import 'local_transaction_service.dart';
import 'local_database_service.dart';
import 'cache_service.dart';
import 'group_service.dart';
import '../models/group.dart';
import 'offline_action_service.dart';


class SyncService {
  final LocalTransactionService _localTransactionService =
      LocalTransactionService();
  final AuthService _authService = AuthService();
  final localCategoryService = LocalCategoryService();

  final GroupService _groupService = GroupService();
  final CacheService _cacheService = CacheService();

  static const String groupsCacheKey = 'groups_cache';

  static const String baseUrl = '${ApiConfig.host}/api/transactions';

  // Pull groups from server and cache for offline use
  Future<void> syncGroups() async {
    try {
      final groups = await _groupService.getGroups();
      final jsonList = groups.map((g) => g.toJson()).toList();
      await _cacheService.saveCache(groupsCacheKey, jsonList);
    } catch (e) {
      debugPrint('Group sync failed: $e');
    }
  }

  // Read cached groups for offline display
  Future<List<Group>> getCachedGroups() async {
    final cached = await _cacheService.getCachedList(groupsCacheKey);
    return cached
        .map((item) => Group.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> syncPendingTransactions() async {
    // 1. Push pending deletes and updates first
    await _pushPendingDeletesAndUpdates();

    // 2. Push pending new transactions
    final pending = await _localTransactionService.getPendingTransactions();

    if (pending.isEmpty) return;

    final token = await _authService.getToken();
    final userId = await _authService.getUserId();

    if (token == null || userId == null) return;

    for (final transaction in pending) {
      try {
        final response = await http
            .post(
              Uri.parse(baseUrl),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'userId': userId,
                'type': transaction['type'],
                'amount': transaction['amount'],
                'description': transaction['description'] ?? '',
                'date': transaction['date'],
                'categoryId': transaction['category_id'],
              }),
            )
            .timeout(const Duration(seconds: 5));

        if (response.statusCode == 200 || response.statusCode == 201) {
          await _localTransactionService.markSynced(
            transaction['id'] as String,
          );
        }
      } catch (e) {
        // Still offline or server error — skip, retry next time
        break;
      }
    }
  }

  // Push locally deleted/updated transactions to server
  Future<void> _pushPendingDeletesAndUpdates() async {
    final db = await LocalDatabaseService.instance.database;
    final token = await _authService.getToken();
    if (token == null) return;

    // Deletes
    final deletes = await db.query(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending_delete'],
    );
    for (final t in deletes) {
      try {
        final response = await http.delete(
          Uri.parse('$baseUrl/${t['id']}'),
          headers: {'Authorization': 'Bearer $token'},
        );
        if (response.statusCode == 200 || response.statusCode == 204) {
          await db.delete(
            'transactions',
            where: 'id = ?',
            whereArgs: [t['id']],
          );
        }
      } catch (_) {}
    }

    // Updates
    final updates = await db.query(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending_update'],
    );
    for (final t in updates) {
      try {
        final response = await http.put(
          Uri.parse('$baseUrl/${t['id']}'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'userId': t['user_id'],
            'type': t['type'],
            'amount': t['amount'],
            'description': t['description'],
            'date': t['date'],
            'categoryId': t['category_id'],
          }),
        );
        if (response.statusCode == 200) {
          await db.update(
            'transactions',
            {'sync_status': 'synced'},
            where: 'id = ?',
            whereArgs: [t['id']],
          );
        }
      } catch (_) {}
    }
  }

  // Pull all personal data from server and store locally (run once on login)
  Future<void> initialSync() async {
    final token = await _authService.getToken();
    final userId = await _authService.getUserId();

    if (token == null || userId == null) return;

    try {
      // 1. Sync transactions
      final txResponse = await http
          .get(
            Uri.parse(baseUrl),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (txResponse.statusCode == 200) {
        final List<dynamic> txData = jsonDecode(txResponse.body);
        await _localTransactionService.replaceAllTransactions(
          userId,
          txData.cast<Map<String, dynamic>>(),
        );
      }

      // 2. Sync categories
      final catResponse = await http
          .get(
            Uri.parse('${ApiConfig.host}/api/categories/me'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (catResponse.statusCode == 200) {
        final List<dynamic> catData = jsonDecode(catResponse.body);
        await localCategoryService.replaceAllCategories(
          catData.cast<Map<String, dynamic>>(),
        );
      }

      // 3. Sync groups (cache for offline)
      await syncGroups();

      // TODO: Add recurring transactions + profile sync here later
    } catch (e) {
      debugPrint('Initial sync failed: $e');
    }
  }

  // Listen for connectivity changes and sync automatically
  void startListening() {
    Connectivity().onConnectivityChanged.listen((result) async {
      final hasInternet = !result.contains(ConnectivityResult.none);

      if (hasInternet) {
        await syncPendingTransactions();
        await syncGroups();

        // Sync queued group actions: add expense, delete expense, settlement
        await OfflineActionService().processQueue();

        RefreshBus.notifyRefresh();
      }
    });
  }
}
