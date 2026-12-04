import 'cache_service.dart';
import 'friend_service.dart';
import 'group_service.dart';

import 'package:flutter/foundation.dart';

class RefreshBus {
  static final ValueNotifier<int> refreshSignal = ValueNotifier(0);
  static void notifyRefresh() => refreshSignal.value++;
}

class PreloadService {
  final CacheService _cacheService = CacheService();
  final FriendService _friendService = FriendService();
  final GroupService _groupService = GroupService();

  /// Call this once on app startup (when online).
  /// Caches friends, friend request count, and groups.
  Future<void> preloadAll() async {
    // Friends + request count
    try {
      final results = await Future.wait([
        _friendService.getFriends(),
        _friendService.getIncomingRequests(),
      ]);

      final friends = results[0] as List;
      final requests = results[1] as List;

      await _cacheService.saveCache(
        'friends_cache',
        friends
            .map((f) => {'id': f.id, 'name': f.name, 'email': f.email})
            .toList(),
      );
      await _cacheService.saveCache('friend_requests_count', [requests.length]);
    } catch (_) {
      // Ignore — will use existing cache offline
    }

    // Groups
    try {
      final groups = await _groupService.getGroups();

      await _cacheService.saveCache(
        'groups_cache',
        groups.map((g) => g.toJson()).toList(),
      );
    } catch (_) {
      // Ignore — will use existing cache offline
    }

    // Preload recently-opened group details
    try {
      final recentIds = await _cacheService.getCachedList('recent_group_ids');
      final ids = recentIds.cast<String>().take(3).toList();

      for (final groupId in ids) {
        try {
          final expenses = await _groupService.getGroupExpenses(groupId);
          await _cacheService.saveCache(
            'group_expenses_$groupId',
            expenses.map((e) => e.toJson()).toList(),
          );

          final balances = await _groupService.getGroupBalances(groupId);
          await _cacheService.saveCache(
            'group_balances_$groupId',
            balances.map((b) => b.toJson()).toList(),
          );

          final settlements = await _groupService.getSettlementSuggestions(
            groupId,
          );
          await _cacheService.saveCache(
            'group_settlements_$groupId',
            settlements.map((s) => s.toJson()).toList(),
          );

          final history = await _groupService.getSettlementHistory(groupId);
          await _cacheService.saveCache(
            'group_settlement_history_$groupId',
            history.map((h) => h.toJson()).toList(),
          );
        } catch (_) {
          // Skip this group if it fails
        }
      }
    } catch (_) {
      // Ignore
    }
  }
}
