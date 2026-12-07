import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';
import '../services/notification_service.dart';

class AuthService {
  static const String baseUrl = ApiConfig.host;
  static const _storage = FlutterSecureStorage();

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'email': email, 'password': password}),
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    final result = _handleResponse(response);

    final token = result['token'];
    final userId = result['id'];
    if (userId != null) {
      await _registerNotificationToken(userId.toString());
    }
    final userName = result['name'] ?? result['username'] ?? email;

    if (token != null) {
      await _storage.write(key: 'jwt_token', value: token.toString());
    }

    if (userId != null) {
      await _storage.write(key: 'user_id', value: userId.toString());
    }

    await _storage.write(key: 'user_name', value: userName.toString());
    await _storage.write(
      key: 'user_email',
      value: (result['email'] ?? email).toString(),
    );
    return result;
  }

  Future<void> _registerNotificationToken(String userId) async {
    try {
      final notificationService = NotificationService();

      final fcmToken = await notificationService.getToken();
      final jwtToken = await getToken();

      if (fcmToken != null && jwtToken != null) {
        await notificationService.saveDeviceToken(
          token: fcmToken,
          jwtToken: jwtToken,
        );
      }
    } catch (e) {
      print('Notification token registration failed: $e');
    }
  }

  Future<Map<String, dynamic>> updateUserName({required String name}) async {
    final token = await getToken();

    if (token == null) {
      throw Exception('Not logged in');
    }

    final response = await http.put(
      Uri.parse('$baseUrl/api/auth/update-profile'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'name': name}),
    );

    return _handleResponse(response);
  }

  Future<String?> getUserEmail() async {
    return await _storage.read(key: 'user_email');
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: 'user_id');
  }

  Future<String?> getToken() async {
    return await _storage.read(key: 'jwt_token');
  }

  Future<String?> getUserName() async {
    return await _storage.read(key: 'user_name');
  }

  Future<double> getMonthlyBudget() async {
    final token = await getToken();

    if (token == null) return 20000;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/auth/budget'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        final budget = double.tryParse(data['budget'].toString());

        if (budget != null) {
          await _storage.write(key: 'monthly_budget', value: budget.toString());

          return budget;
        }
      }
    } catch (_) {
      // Fall back to locally saved budget.
    }

    final value = await _storage.read(key: 'monthly_budget');

    if (value == null) return 20000;

    return double.tryParse(value) ?? 20000;
  }

  Future<void> setMonthlyBudget(double budget) async {
    // Save locally FIRST — works offline
    await _storage.write(key: 'monthly_budget', value: budget.toString());

    try {
      final token = await getToken();
      if (token == null) return;

      await http.put(
        Uri.parse('$baseUrl/api/auth/budget'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'budget': budget}),
      );
    } catch (_) {
      // Offline — local value already saved, syncs when online
    }
  }

  Future<void> saveUserName(String name) async {
    await _storage.write(key: 'user_name', value: name);
  }

  Future<void> logout() async {
    await _storage.deleteAll();
  }

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final token = await getToken();

    if (token == null) {
      throw Exception('Not logged in');
    }

    final response = await http.put(
      Uri.parse('$baseUrl/api/auth/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      }),
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/verify-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'otp': otp}),
    );

    final result = _handleResponse(response);

    final token = result['token'];
    final userId = result['id'];
    final userName = result['name'] ?? email;

    if (token != null) {
      await _storage.write(key: 'jwt_token', value: token.toString());
    }

    if (userId != null) {
      await _storage.write(key: 'user_id', value: userId.toString());
    }

    await _storage.write(key: 'user_name', value: userName.toString());
    await _storage.write(key: 'user_email', value: email);

    return result;
  }

  Future<Map<String, dynamic>> resendOtp({required String email}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/resend-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> forgotPassword({required String email}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp,
        'newPassword': newPassword,
      }),
    );

    return _handleResponse(response);
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final dynamic body = jsonDecode(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body as Map<String, dynamic>;
    }

    final message = body is Map && body['message'] != null
        ? body['message'].toString()
        : 'Request failed';

    throw Exception(message);
  }
}