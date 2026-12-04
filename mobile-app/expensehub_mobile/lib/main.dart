import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'screens/login_screen.dart';
import 'services/local_database_service.dart';
import 'services/notification_service.dart';
import 'services/offline_action_service.dart';
import 'services/sync_service.dart';
import 'utils/app_navigator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Initialize local database for offline-first personal expenses
  final localDb = LocalDatabaseService.instance;
  final database = await localDb.database;
  debugPrint('Local database ready: ${database.path}');

  // Initialize notifications before UI starts
  final notificationService = NotificationService();
  await notificationService.initialize();

  try {
    final token = await notificationService.getToken();
    debugPrint('FCM TOKEN: $token');
  } catch (e) {
    debugPrint('Notification token registration failed: $e');
  }

  // Start listening for connectivity changes to auto-sync pending items
  final syncService = SyncService();
  syncService.startListening();

  // Sync pending offline actions and cached data when app starts
  try {
    await syncService.syncPendingTransactions();
    await syncService.syncGroups();

    // Upload queued group actions:
    // add group expense, delete group expense, record settlement
    await OfflineActionService().processQueue();
  } catch (e) {
    debugPrint('Startup sync failed: $e');
  }

  runApp(const ExpenseHubApp());
}

class ExpenseHubApp extends StatelessWidget {
  const ExpenseHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ExpenseHub',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      navigatorKey: appNavigatorKey,
      home: const AuthGate(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ExpenseHub')),
      body: Center(
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const LoginScreen(),
              ),
            );
          },
          child: const Text('Go to Login'),
        ),
      ),
    );
  }
}