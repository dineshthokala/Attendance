import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Manages Supabase Realtime channel subscriptions for live data sync.
///
/// Subscribes to `attendance_records` and `user_settings` changes filtered
/// by the current user's ID.  When a change is detected, the provided
/// callbacks fire so the rest of the app can refresh its state.
class RealtimeService {
  RealtimeChannel? _recordsChannel;
  RealtimeChannel? _settingsChannel;

  /// Start listening for Postgres changes on both tables.
  ///
  /// Safe to call multiple times — previous subscriptions are torn down first.
  void subscribe({
    required String userId,
    required VoidCallback onRecordsChange,
    required VoidCallback onSettingsChange,
  }) {
    dispose(); // tear down any existing channels

    final client = Supabase.instance.client;

    try {
      _recordsChannel = client
          .channel('records_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'attendance_records',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => onRecordsChange(),
          )
          .subscribe();

      _settingsChannel = client
          .channel('settings_$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'user_settings',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => onSettingsChange(),
          )
          .subscribe();

      debugPrint('REALTIME: Subscribed for user $userId');
    } catch (e) {
      debugPrint('REALTIME: Subscription error — $e');
    }
  }

  /// Unsubscribe and release both channels.
  void dispose() {
    final client = Supabase.instance.client;
    if (_recordsChannel != null) {
      client.removeChannel(_recordsChannel!);
      _recordsChannel = null;
    }
    if (_settingsChannel != null) {
      client.removeChannel(_settingsChannel!);
      _settingsChannel = null;
    }
  }
}
