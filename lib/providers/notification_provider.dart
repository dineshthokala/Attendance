import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notification_model.dart';

/// Manages the in-app notification list.
///
/// Uses a singleton so both the widget tree (via ChangeNotifierProvider.value)
/// and other providers / services can access it without a BuildContext.
///
/// Persists the last [_maxStored] notifications in SharedPreferences.
class NotificationProvider extends ChangeNotifier {
  static final NotificationProvider instance = NotificationProvider._();
  NotificationProvider._() {
    _loadFromPrefs();
  }

  static const int _maxStored = 50;
  static const String _prefsKey = 'in_app_notifications';

  final List<AppNotification> _notifications = [];

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  // ── Mutations ────────────────────────────────────────────────────────────

  /// Add a notification to the top of the list.
  void addNotification(AppNotification notification) {
    _notifications.insert(0, notification);
    // Trim to max
    if (_notifications.length > _maxStored) {
      _notifications.removeRange(_maxStored, _notifications.length);
    }
    _persist();
    notifyListeners();
  }

  void markAsRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1 && !_notifications[idx].isRead) {
      _notifications[idx].isRead = true;
      _persist();
      notifyListeners();
    }
  }

  void markAllRead() {
    bool changed = false;
    for (final n in _notifications) {
      if (!n.isRead) {
        n.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      _persist();
      notifyListeners();
    }
  }

  void removeNotification(String id) {
    _notifications.removeWhere((n) => n.id == id);
    _persist();
    notifyListeners();
  }

  void clearAll() {
    _notifications.clear();
    _persist();
    notifyListeners();
  }

  // ── Persistence ──────────────────────────────────────────────────────────

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(_prefsKey);
      if (raw != null) {
        _notifications.clear();
        for (final json in raw) {
          try {
            _notifications.add(AppNotification.fromJson(json));
          } catch (_) {
            // skip corrupt entries
          }
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('NotificationProvider: load error — $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _notifications.map((n) => n.toJson()).toList();
      await prefs.setStringList(_prefsKey, list);
    } catch (e) {
      debugPrint('NotificationProvider: persist error — $e');
    }
  }
}
