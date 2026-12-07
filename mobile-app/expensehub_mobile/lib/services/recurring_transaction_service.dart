import 'dart:convert';

import 'package:expensehub_mobile/config/api_config.dart';
import 'package:http/http.dart' as http;

import '../models/recurring_transaction.dart';
import 'auth_service.dart';

class RecurringTransactionService {
  final AuthService authService = AuthService();

  static const String baseUrl =
      '${ApiConfig.host}/api/recurring-transactions';

  Future<Map<String, String>> _getHeaders() async {
    final token = await authService.getToken();

    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<void> pauseRecurringTransaction(String id) async {
    final headers = await _getHeaders();

    final response = await http.put(
      Uri.parse('$baseUrl/$id/pause'),
      headers: headers,
    );

    if (response.statusCode >= 400) {
      throw Exception('Failed to pause recurring transaction');
    }
  }

  Future<void> resumeRecurringTransaction(String id) async {
    final headers = await _getHeaders();

    final response = await http.put(
      Uri.parse('$baseUrl/$id/resume'),
      headers: headers,
    );

    if (response.statusCode >= 400) {
      throw Exception('Failed to resume recurring transaction');
    }
  }

  Future<List<RecurringTransaction>> getRecurringTransactions() async {
    final headers = await _getHeaders();

    final response = await http.get(Uri.parse(baseUrl), headers: headers);

    if (response.statusCode != 200) {
      throw Exception('Failed to load recurring transactions');
    }

    final List<dynamic> data = jsonDecode(response.body);

    return data
        .map(
          (item) => RecurringTransaction.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<RecurringTransaction> createRecurringTransaction(
    RecurringTransaction transaction,
  ) async {
    final headers = await _getHeaders();

    final response = await http.post(
      Uri.parse(baseUrl),
      headers: headers,
      body: jsonEncode(transaction.toJson()),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to create recurring transaction');
    }

    return RecurringTransaction.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<void> deleteRecurringTransaction(String id) async {
    final headers = await _getHeaders();

    final response = await http.delete(
      Uri.parse('$baseUrl/$id'),
      headers: headers,
    );

    if (response.statusCode != 200 && response.statusCode != 204) {
      throw Exception('Failed to delete recurring transaction');
    }
  }

  Future<RecurringTransaction> updateRecurringTransaction(
    RecurringTransaction transaction,
  ) async {
    final headers = await _getHeaders();

    final response = await http.put(
      Uri.parse('$baseUrl/${transaction.id}'),
      headers: headers,
      body: jsonEncode(transaction.toJson()),
    );

    if (response.statusCode >= 400) {
      throw Exception('Failed to update recurring transaction');
    }

    return RecurringTransaction.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }
}
