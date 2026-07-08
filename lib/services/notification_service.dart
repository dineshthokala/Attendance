import 'dart:io';
import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notification prefs (times, enabled flags) are stored in SharedPreferences
/// because they are device-local — the same user on a different device would
/// want different reminder times.  Attendance data lives in Supabase.
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  // ── IDs (scheduled) ────────────────────────────────────────────────────────
  static const int _checkinId = 1;
  static const int _leaveById = 2;
  static const int _shiftCompleteId = 3;
  static const int _missedCheckoutId = 4;

  // Instant notification IDs start at 1000+ to avoid collisions with scheduled.
  static final _rng = Random();
  static int _nextInstantId() => 1000 + _rng.nextInt(0x7FFFFFFF - 1000);

  // ── SharedPrefs keys ──────────────────────────────────────────────────────
  static const String checkinEnabledKey = 'notif_checkin_enabled';
  static const String checkinHourKey = 'notif_checkin_hour';
  static const String checkinMinuteKey = 'notif_checkin_minute';
  static const String leaveByEnabledKey = 'notif_leaveby_enabled';
  static const String leaveByOffsetKey = 'notif_leaveby_offset_mins';

  // ── Init ──────────────────────────────────────────────────────────────────

  /// Safe to call multiple times — no-ops after first call.
  /// Timezone is already initialised in main.dart before this runs.
  Future<void> init() async {
    if (_initialized) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  /// Prompts the OS permission dialog once.
  Future<bool> requestPermissions() async {
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    return false;
  }

  // ── Notification details ──────────────────────────────────────────────────

  NotificationDetails get _details => const NotificationDetails(
    android: AndroidNotificationDetails(
      'attendance_reminders',
      'Attendance Reminders',
      channelDescription: 'Check-in and leave-by reminders',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  NotificationDetails get _smartDetails => const NotificationDetails(
    android: AndroidNotificationDetails(
      'attendance_smart',
      'Smart Alerts',
      channelDescription:
          'Overtime, shift complete, and missed checkout alerts',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  // ── Instant (real system) notifications ────────────────────────────────────

  /// Fires an immediate OS-level notification that appears in the system
  /// notification tray, lock screen, and heads-up display — exactly like
  /// any real app.  Call this whenever you want to push a notification
  /// that the user should see even if the app is in the background.
  Future<void> showInstant({
    required String title,
    required String body,
    bool smart = true,
  }) async {
    await init(); // no-op if already initialised
    await _plugin.show(
      _nextInstantId(),
      title,
      body,
      smart ? _smartDetails : _details,
    );
  }

  // ── Check-in reminder ─────────────────────────────────────────────────────

  Future<void> scheduleCheckinReminder({
    required int hour,
    required int minute,
    bool fromTomorrow = false,
  }) async {
    await _plugin.cancel(_checkinId);
    final now = tz.TZDateTime.now(tz.local);
    var fire = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (fromTomorrow || fire.isBefore(now)) {
      fire = fire.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      _checkinId,
      'Don\'t forget to check in! 👋',
      'You haven\'t logged your attendance yet today.',
      fire,
      _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelCheckinReminder() => _plugin.cancel(_checkinId);

  // ── Leave-by reminder ─────────────────────────────────────────────────────

  Future<void> scheduleLeaveByReminder({
    required DateTime leaveByTime,
    required int minutesBefore,
  }) async {
    await _plugin.cancel(_leaveById);
    final notifyAt = leaveByTime.subtract(Duration(minutes: minutesBefore));
    if (notifyAt.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(notifyAt, tz.local);
    final title = minutesBefore == 0
        ? 'Time to leave! 🏃'
        : '$minutesBefore min until your shift ends ⏰';

    await _plugin.zonedSchedule(
      _leaveById,
      title,
      'Your shift target is ${_fmtTime(leaveByTime)}.',
      tzTime,
      _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelLeaveByReminder() => _plugin.cancel(_leaveById);

  // ── Shift-complete notification ───────────────────────────────────────────

  /// Fires exactly when the user's shift target is reached.
  Future<void> scheduleShiftCompleteAlert({
    required DateTime fireAt,
    required String targetLabel,
  }) async {
    await _plugin.cancel(_shiftCompleteId);
    if (fireAt.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(fireAt, tz.local);
    await _plugin.zonedSchedule(
      _shiftCompleteId,
      'Shift target reached! 🎯',
      'You\'ve completed your $targetLabel shift. Great work!',
      tzTime,
      _smartDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelShiftCompleteAlert() => _plugin.cancel(_shiftCompleteId);

  // ── Missed-checkout reminder ──────────────────────────────────────────────

  /// Fires 5 minutes after the expected checkout time.
  Future<void> scheduleMissedCheckoutReminder({
    required DateTime expectedCheckout,
  }) async {
    await _plugin.cancel(_missedCheckoutId);
    final fireAt = expectedCheckout.add(const Duration(minutes: 5));
    if (fireAt.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(fireAt, tz.local);
    await _plugin.zonedSchedule(
      _missedCheckoutId,
      'Still checked in! ⚠️',
      'Your shift ended at ${_fmtTime(expectedCheckout)}. Don\'t forget to check out.',
      tzTime,
      _smartDetails,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelMissedCheckoutReminder() =>
      _plugin.cancel(_missedCheckoutId);

  // ── Sync helper ───────────────────────────────────────────────────────────

  Future<void> syncNotifications({
    required dynamic todayRecord,
    required double workDurationHours,
  }) async {
    final prefs = await loadPrefs();
    final checkinOn = prefs['checkinEnabled'] as bool;
    final checkinHour = prefs['checkinHour'] as int;
    final checkinMin = prefs['checkinMinute'] as int;
    final leaveByOn = prefs['leaveByEnabled'] as bool;
    final leaveByOffset = prefs['leaveByOffset'] as int;

    final h = workDurationHours.toInt();
    final m = ((workDurationHours - h) * 60).round();
    final shiftLabel = m == 0 ? '${h}h' : '${h}h ${m}m';

    if (todayRecord == null) {
      // ── No session today ──────────────────────────────────────────────
      if (checkinOn) {
        await scheduleCheckinReminder(hour: checkinHour, minute: checkinMin);
      } else {
        await cancelCheckinReminder();
      }
      await cancelLeaveByReminder();
      await cancelShiftCompleteAlert();
      await cancelMissedCheckoutReminder();
    } else if (todayRecord.officeOutTime == null) {
      // ── Active session (checked in, not out) ──────────────────────────
      await cancelCheckinReminder();

      final inTime = DateTime.parse(todayRecord.officeInTime as String);
      final expectedCheckout = inTime.add(Duration(hours: h, minutes: m));

      if (leaveByOn) {
        await scheduleLeaveByReminder(
          leaveByTime: expectedCheckout,
          minutesBefore: leaveByOffset,
        );
      } else {
        await cancelLeaveByReminder();
      }

      // Smart notifications
      await scheduleShiftCompleteAlert(
        fireAt: expectedCheckout,
        targetLabel: shiftLabel,
      );
      await scheduleMissedCheckoutReminder(expectedCheckout: expectedCheckout);
    } else {
      // ── Session complete (checked out) ────────────────────────────────
      await cancelLeaveByReminder();
      await cancelShiftCompleteAlert();
      await cancelMissedCheckoutReminder();

      if (checkinOn) {
        await scheduleCheckinReminder(
          hour: checkinHour,
          minute: checkinMin,
          fromTomorrow: true,
        );
      } else {
        await cancelCheckinReminder();
      }
    }
  }

  // ── Prefs ─────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    return {
      'checkinEnabled': p.getBool(checkinEnabledKey) ?? false,
      'checkinHour': p.getInt(checkinHourKey) ?? 9,
      'checkinMinute': p.getInt(checkinMinuteKey) ?? 0,
      'leaveByEnabled': p.getBool(leaveByEnabledKey) ?? false,
      'leaveByOffset': p.getInt(leaveByOffsetKey) ?? 15,
    };
  }

  Future<void> saveCheckinPrefs({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(checkinEnabledKey, enabled);
    await p.setInt(checkinHourKey, hour);
    await p.setInt(checkinMinuteKey, minute);
  }

  Future<void> saveLeaveByPrefs({
    required bool enabled,
    required int offset,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(leaveByEnabledKey, enabled);
    await p.setInt(leaveByOffsetKey, offset);
  }

  // ── Util ──────────────────────────────────────────────────────────────────

  String _fmtTime(DateTime t) {
    final h = t.hour > 12 ? t.hour - 12 : (t.hour == 0 ? 12 : t.hour);
    final m = t.minute.toString().padLeft(2, '0');
    final p = t.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $p';
  }
}
