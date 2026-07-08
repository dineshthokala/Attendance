import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/attendance_record.dart';
import '../models/notification_model.dart';
import '../providers/notification_provider.dart';
import '../services/database_helper.dart';
import '../services/notification_service.dart';
import '../services/realtime_service.dart';

class AttendanceProvider extends ChangeNotifier {
  AttendanceRecord? _todayRecord;
  List<AttendanceRecord> _allRecords = [];
  double _workDurationHours = 9.0;
  bool _isLoading = false;

  // SharedPrefs key — same one the old local build used, so existing installs
  // carry their saved value forward without any migration.
  static const _durationKey = 'work_duration_hours';

  // Track whether an overtime in-app notification was already fired for today
  // so we don't spam the user on every loadData() cycle.
  static const _overtimeFiredKey = 'overtime_notif_fired_date';

  final RealtimeService _realtime = RealtimeService();

  AttendanceRecord? get todayRecord => _todayRecord;
  List<AttendanceRecord> get allRecords => _allRecords;
  double get workDurationHours => _workDurationHours;
  double get workingHours => _workDurationHours;
  bool get isLoading => _isLoading;

  // ── Shift labels ──────────────────────────────────────────────────────────

  String get shiftLabel {
    final h = _workDurationHours.toInt();
    final m = ((_workDurationHours - h) * 60).round();
    return m == 0 ? '${h}h shift' : '${h}h ${m}m shift';
  }

  String get shiftTargetLabel {
    final h = _workDurationHours.toInt();
    final m = ((_workDurationHours - h) * 60).round();
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  // ── Init ─────────────────────────────────────────────────────────────────

  AttendanceProvider() {
    _init();
  }

  Future<void> _init() async {
    await NotificationService.instance.init();
    await _loadDurationFromPrefs(); // fast — always finishes before first frame
    notifyListeners(); // paint the correct value immediately
    _syncDurationFromSupabase(); // fire-and-forget background sync
    await loadData();
    _startRealtime();
  }

  /// Starts Supabase Realtime subscriptions for live data sync.
  void _startRealtime() {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    _realtime.subscribe(
      userId: user.id,
      onRecordsChange: () {
        debugPrint('REALTIME: attendance_records changed — refreshing');
        loadData();
      },
      onSettingsChange: () {
        debugPrint('REALTIME: user_settings changed — syncing duration');
        _syncDurationFromSupabase();
      },
    );
  }

  @override
  void dispose() {
    _realtime.dispose();
    super.dispose();
  }

  /// Reads working hours from SharedPreferences — completes in <5 ms.
  /// This is the source of truth for the UI; no async race possible.
  Future<void> _loadDurationFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _workDurationHours = prefs.getDouble(_durationKey) ?? 9.0;
  }

  /// Pulls the value from Supabase and reconciles with local prefs.
  /// Called once at startup in the background; never blocks the UI.
  Future<void> _syncDurationFromSupabase() async {
    try {
      final remote = await DatabaseHelper.instance.getWorkDuration();
      final prefs = await SharedPreferences.getInstance();
      final local = prefs.getDouble(_durationKey) ?? 9.0;

      // Remote wins only if it differs — this handles the case where the user
      // changed the value on another device.
      if ((remote - local).abs() > 0.001) {
        _workDurationHours = remote;
        await prefs.setDouble(_durationKey, remote);
        notifyListeners();
      }
    } catch (_) {
      // Network unavailable — local value is already in use, carry on.
    }
  }

  Future<void> setWorkDuration(double hours) async {
    _workDurationHours = hours;

    // 1. Persist locally first — instant, survives offline.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_durationKey, hours);

    // 2. Sync to Supabase in the background — don't await so the UI isn't blocked.
    DatabaseHelper.instance.saveWorkDuration(hours).catchError((_) {});

    await NotificationService.instance.syncNotifications(
      todayRecord: _todayRecord,
      workDurationHours: _workDurationHours,
    );
    notifyListeners();
  }

  // ── Data loading ──────────────────────────────────────────────────────────

  String get _currentDate => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> loadData() async {
    _isLoading = true;
    notifyListeners();
    try {
      _todayRecord = await DatabaseHelper.instance.getRecordByDate(
        _currentDate,
      );
      _allRecords = await DatabaseHelper.instance.getAllRecords();
      await NotificationService.instance.syncNotifications(
        todayRecord: _todayRecord,
        workDurationHours: _workDurationHours,
      );

      // Check for overtime while we're at it
      _checkOvertimeAndNotify();
    } catch (e) {
      debugPrint('Error loading data: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ── Check-in / Check-out ──────────────────────────────────────────────────

  Future<void> officeIn({DateTime? manualTime}) async {
    debugPrint('PROVIDER: officeIn() called. manualTime: $manualTime');
    debugPrint('PROVIDER: Current _todayRecord: ${_todayRecord?.toMap()}');

    if (_todayRecord != null && _todayRecord!.officeOutTime == null) {
      debugPrint('PROVIDER: Active session already exists. Aborting officeIn.');
      return;
    }

    final timeToUse = manualTime ?? DateTime.now();
    debugPrint('PROVIDER: Checking in at: $timeToUse');

    final newRecord = AttendanceRecord(
      date: _currentDate,
      officeInTime: timeToUse.toIso8601String(),
    );
    debugPrint('PROVIDER: Inserting new record: ${newRecord.toMap()}');

    try {
      await DatabaseHelper.instance.insertRecord(newRecord);
      debugPrint('PROVIDER: Insert successful. Reloading data...');

      // Reset the overtime flag for a new session
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_overtimeFiredKey);

      await loadData();
    } catch (e, st) {
      debugPrint('PROVIDER: Insert failed! $e\n$st');
      rethrow;
    }
  }

  Future<void> officeOut({DateTime? manualTime}) async {
    debugPrint('PROVIDER: officeOut() called. manualTime: $manualTime');
    if (_todayRecord == null || _todayRecord!.officeOutTime != null) {
      debugPrint('PROVIDER: No active session to check out from. Aborting.');
      return;
    }

    final timeToUse = manualTime ?? DateTime.now();
    final inTime = DateTime.parse(_todayRecord!.officeInTime);
    debugPrint('PROVIDER: Checking out at: $timeToUse (In time: $inTime)');

    if (timeToUse.isBefore(inTime)) {
      debugPrint('PROVIDER: Error: Check-out time is earlier than check-in.');
      throw Exception('Check-out time cannot be earlier than check-in time.');
    }

    final totalHours = timeToUse.difference(inTime).inMinutes / 60.0;
    final updated = _todayRecord!.copyWith(
      officeOutTime: timeToUse.toIso8601String(),
      totalHours: totalHours,
    );
    debugPrint('PROVIDER: Updating record: ${updated.toMap()}');

    try {
      await DatabaseHelper.instance.updateRecord(updated);
      debugPrint('PROVIDER: Update successful. Reloading data...');

      // Add shift-complete in-app notification
      _addShiftCompleteNotification(totalHours);

      await loadData();
    } catch (e, st) {
      debugPrint('PROVIDER: Update failed! $e\n$st');
      rethrow;
    }
  }

  // ── Record editing ────────────────────────────────────────────────────────

  Future<void> updateRecordTimes(int id, DateTime inDt, DateTime outDt) async {
    if (outDt.isBefore(inDt)) {
      throw Exception('Check-out time cannot be earlier than check-in time.');
    }

    final totalHours = outDt.difference(inDt).inMinutes / 60.0;
    final existing = _allRecords.firstWhere((r) => r.id == id);
    final updated = existing.copyWith(
      officeInTime: inDt.toIso8601String(),
      officeOutTime: outDt.toIso8601String(),
      totalHours: totalHours,
    );

    await DatabaseHelper.instance.updateRecord(updated);
    await loadData();
  }

  Future<void> deleteRecord(int id) async {
    await DatabaseHelper.instance.deleteRecord(id);
    await loadData();
  }

  // ── Smart in-app notifications ────────────────────────────────────────────

  void _checkOvertimeAndNotify() {
    if (_todayRecord == null || _todayRecord!.officeOutTime != null) return;

    final inTime = DateTime.parse(_todayRecord!.officeInTime);
    final elapsed = DateTime.now().difference(inTime).inMinutes / 60.0;

    if (elapsed > _workDurationHours) {
      _addOvertimeNotification(elapsed);
    }
  }

  Future<void> _addOvertimeNotification(double elapsedHours) async {
    // Only fire once per day to avoid spamming
    final prefs = await SharedPreferences.getInstance();
    final firedDate = prefs.getString(_overtimeFiredKey);
    if (firedDate == _currentDate) return;

    await prefs.setString(_overtimeFiredKey, _currentDate);

    final overtime = elapsedHours - _workDurationHours;
    final overtimeStr = formatDurationFromMinutes(overtime * 60);

    final title = 'Overtime Alert ⚠️';
    final body =
        'You\'ve exceeded your $shiftTargetLabel target by $overtimeStr. Consider checking out!';

    // Real OS-level notification (notification center / lock screen)
    NotificationService.instance.showInstant(title: title, body: body);

    // In-app notification center
    NotificationProvider.instance.addNotification(
      AppNotification(
        id: 'overtime_$_currentDate',
        title: title,
        body: body,
        type: 'overtime',
        timestamp: DateTime.now(),
      ),
    );
  }

  void _addShiftCompleteNotification(double totalHours) {
    final workedStr = formatDurationFromMinutes(totalHours * 60);
    final isOvertime = totalHours > _workDurationHours;

    final title = isOvertime
        ? 'Overtime Shift Complete 💪'
        : 'Shift Complete 🎯';
    final body = isOvertime
        ? 'You worked $workedStr today — ${formatDurationFromMinutes((totalHours - _workDurationHours) * 60)} overtime!'
        : 'You worked $workedStr today. Great job!';

    // Real OS-level notification (notification center / lock screen)
    NotificationService.instance.showInstant(title: title, body: body);

    // In-app notification center
    NotificationProvider.instance.addNotification(
      AppNotification(
        id: 'shift_complete_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        body: body,
        type: 'shift_complete',
        timestamp: DateTime.now(),
      ),
    );
  }
  // ── Analytics ─────────────────────────────────────────────────────────────

  int get totalDaysWorked =>
      _allRecords.where((r) => r.totalHours != null).length;

  double get totalHoursWorked =>
      _allRecords.fold(0.0, (sum, r) => sum + (r.totalHours ?? 0.0));

  double get averageHoursPerDay {
    if (totalDaysWorked == 0) return 0.0;
    return totalHoursWorked / totalDaysWorked;
  }

  double get totalOvertimeHours => _allRecords
      .where((r) => r.totalHours != null && r.totalHours! > _workDurationHours)
      .fold(0.0, (sum, r) => sum + (r.totalHours! - _workDurationHours));

  // ── Formatted getters ─────────────────────────────────────────────────────

  String get totalHoursFormatted =>
      formatDurationFromMinutes(totalHoursWorked * 60);

  String get averageHoursFormatted =>
      formatDurationFromMinutes(averageHoursPerDay * 60);

  String get totalOvertimeFormatted =>
      formatDurationFromMinutes(totalOvertimeHours * 60);

  // ── Static helpers ────────────────────────────────────────────────────────

  static String formatDurationFromMinutes(num totalMinutes) {
    final mins = totalMinutes.round();
    if (mins <= 0) return '0h';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static String formatDuration(num totalMinutes) =>
      formatDurationFromMinutes(totalMinutes);
}
