import 'package:flutter/foundation.dart';

// ============================================================
// DELIVERY STATE SERVICE
// Bridges rider-selection / dispatch callbacks into the UI.
// Register as ChangeNotifierProvider in main.dart.
// ============================================================
class DeliveryStateService extends ChangeNotifier {
  bool _isDispatching = false;
  String _latestMessage = '';
  final List<String> _log = [];

  bool   get isDispatching  => _isDispatching;
  String get latestMessage   => _latestMessage;
  List<String> get log       => List.unmodifiable(_log);

  // Call this before deployOrder() begins
  void startDispatching() {
    _isDispatching = true;
    _latestMessage = '';
    _log.clear();
    notifyListeners();
  }

  // Callback compatible with RiderSelectionService.onStatusUpdate
  void updateStatus(String message) {
    _latestMessage = message;
    _log.add(message);
    notifyListeners();
  }

  // Call this after deployOrder() finishes (success or error)
  void finishDispatching() {
    _isDispatching = false;
    notifyListeners();
  }

  void reset() {
    _isDispatching = false;
    _latestMessage = '';
    _log.clear();
    notifyListeners();
  }
}
