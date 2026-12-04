import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  ConnectivityService._privateConstructor();
  static final ConnectivityService instance =
      ConnectivityService._privateConstructor();

  final Connectivity _connectivity = Connectivity();
  final _controller = StreamController<bool>.broadcast();

  Stream<bool> get onlineStream => _controller.stream;

  Future<bool> isOnline() async {
    final result = await _connectivity.checkConnectivity();

    if (result is List<ConnectivityResult>) {
      return !result.contains(ConnectivityResult.none);
    }

    return result != ConnectivityResult.none;
  }

  void startListening() {
    _connectivity.onConnectivityChanged.listen((result) {
      final bool online = result is List<ConnectivityResult>
          ? !result.contains(ConnectivityResult.none)
          : result != ConnectivityResult.none;

      _controller.add(online);
    });
  }
}