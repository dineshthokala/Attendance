// ignore_for_file: deprecated_member_use

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/attendance_provider.dart';
import '../services/notification_service.dart';

enum _SettingsView { main, workingHours, reminders }

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // ── Working hours state ───────────────────────────────────────────────────
  double _sliderValue = 9.0;
  bool _saved = false;
  // _synced flag removed — provider now loads from SharedPreferences
  // synchronously before the first notifyListeners(), so initState always
  // captures the correct value with no race condition.

  // ── Notification state ────────────────────────────────────────────────────
  bool _checkinEnabled = false;
  int _checkinHour = 9;
  int _checkinMinute = 0;
  bool _leaveByEnabled = false;
  int _leaveByOffset = 15;
  bool _notifsLoaded = false;

  // ── Sign-out state ────────────────────────────────────────────────────────
  bool _signingOut = false;

  // ── View state ────────────────────────────────────────────────────────────
  _SettingsView _currentView = _SettingsView.main;

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    _sliderValue = provider.workDurationHours;
    // Listen for the background Supabase sync that may update the value
    // (e.g. user changed it on another device).
    provider.addListener(_onProviderUpdate);
    _loadNotifPrefs();
  }

  /// Called when the provider notifies — only updates the slider if the user
  /// hasn't touched it since the screen opened (i.e. _saved is still false).
  void _onProviderUpdate() {
    if (!_saved && mounted) {
      final provider = Provider.of<AttendanceProvider>(context, listen: false);
      final remote = provider.workDurationHours;
      if ((remote - _sliderValue).abs() > 0.001) {
        setState(() => _sliderValue = remote);
      }
    }
  }

  @override
  void dispose() {
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    provider.removeListener(_onProviderUpdate);
    super.dispose();
  }

  // ── Notification prefs ────────────────────────────────────────────────────

  Future<void> _loadNotifPrefs() async {
    final prefs = await NotificationService.instance.loadPrefs();
    if (!mounted) return;
    setState(() {
      _checkinEnabled = prefs['checkinEnabled'] as bool;
      _checkinHour = prefs['checkinHour'] as int;
      _checkinMinute = prefs['checkinMinute'] as int;
      _leaveByEnabled = prefs['leaveByEnabled'] as bool;
      _leaveByOffset = prefs['leaveByOffset'] as int;
      _notifsLoaded = true;
    });
  }

  Future<void> _onCheckinToggle(bool val) async {
    if (val) await NotificationService.instance.requestPermissions();
    setState(() => _checkinEnabled = val);
    await NotificationService.instance.saveCheckinPrefs(
      enabled: val,
      hour: _checkinHour,
      minute: _checkinMinute,
    );
    if (!mounted) return;
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    await NotificationService.instance.syncNotifications(
      todayRecord: provider.todayRecord,
      workDurationHours: provider.workDurationHours,
    );
  }

  Future<void> _onLeaveByToggle(bool val) async {
    if (val) await NotificationService.instance.requestPermissions();
    setState(() => _leaveByEnabled = val);
    await NotificationService.instance.saveLeaveByPrefs(
      enabled: val,
      offset: _leaveByOffset,
    );
    if (!mounted) return;
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    await NotificationService.instance.syncNotifications(
      todayRecord: provider.todayRecord,
      workDurationHours: provider.workDurationHours,
    );
  }

  Future<void> _pickCheckinTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _checkinHour, minute: _checkinMinute),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Colors.black,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Colors.black,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _checkinHour = picked.hour;
      _checkinMinute = picked.minute;
    });
    await NotificationService.instance.saveCheckinPrefs(
      enabled: _checkinEnabled,
      hour: _checkinHour,
      minute: _checkinMinute,
    );
    if (_checkinEnabled) {
      if (!mounted) return;
      final provider = Provider.of<AttendanceProvider>(context, listen: false);
      await NotificationService.instance.syncNotifications(
        todayRecord: provider.todayRecord,
        workDurationHours: provider.workDurationHours,
      );
    }
  }

  Future<void> _onLeaveByOffsetChanged(int offset) async {
    setState(() => _leaveByOffset = offset);
    await NotificationService.instance.saveLeaveByPrefs(
      enabled: _leaveByEnabled,
      offset: offset,
    );
    if (_leaveByEnabled) {
      if (!mounted) return;
      final provider = Provider.of<AttendanceProvider>(context, listen: false);
      await NotificationService.instance.syncNotifications(
        todayRecord: provider.todayRecord,
        workDurationHours: provider.workDurationHours,
      );
    }
  }

  // ── Working hours ─────────────────────────────────────────────────────────

  String _formatHours(double value) {
    final h = value.toInt();
    final m = ((value - h) * 60).round();
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String _fmtCheckinTime() {
    final dt = DateTime(2000, 1, 1, _checkinHour, _checkinMinute);
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _pickTargetDuration() async {
    final initialHours = _sliderValue.truncate();
    final initialMins = ((_sliderValue - initialHours) * 60).round();

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHours, minute: initialMins),
      helpText: 'SET SHIFT DURATION',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.black,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
            timePickerTheme: const TimePickerThemeData(
              helpTextStyle: TextStyle(
                fontWeight: FontWeight.w900,
                color: Colors.black,
                letterSpacing: 1.5,
                fontSize: 12,
              ),
            ),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
        );
      },
    );

    if (picked != null) {
      final val = picked.hour + (picked.minute / 60.0);
      if (val > 0) {
        setState(() {
          _sliderValue = val;
          _saved = false;
        });
      }
    }
  }

  Future<void> _save() async {
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    await provider.setWorkDuration(_sliderValue);
    setState(() => _saved = true);
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _saved = false);
  }

  // ── Sign out ──────────────────────────────────────────────────────────────

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Colors.black, width: 2),
        ),
        title: const Text(
          'SIGN OUT',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'Your data is saved in the cloud. You can sign back in anytime.',
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'SIGN OUT',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.055;
    final isSmall = size.width < 370;
    const navBarHeight = 68.0 + 32.0;
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';

    return PopScope(
      canPop: _currentView == _SettingsView.main,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _currentView != _SettingsView.main) {
          setState(() => _currentView = _SettingsView.main);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: _buildCurrentView(hPad, isSmall, navBarHeight, email),
        ),
      ),
    );
  }

  Widget _buildCurrentView(
    double hPad,
    bool isSmall,
    double navBarHeight,
    String email,
  ) {
    switch (_currentView) {
      case _SettingsView.main:
        return _buildMainView(hPad, isSmall, navBarHeight, email);
      case _SettingsView.workingHours:
        return _buildWorkingHoursView(hPad, isSmall, navBarHeight);
      case _SettingsView.reminders:
        return _buildRemindersView(hPad, isSmall, navBarHeight);
    }
  }

  Widget _buildMainView(
    double hPad,
    bool isSmall,
    double navBarHeight,
    String email,
  ) {
    return SingleChildScrollView(
      key: const ValueKey('main_view'),
      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, navBarHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader('SETTINGS', 'Preferences', isSmall),
          const SizedBox(height: 28),

          _glassCard(
            isSmall: isSmall,
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(
                      email.isNotEmpty ? email[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SIGNED IN AS',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.black54,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        style: TextStyle(
                          fontSize: isSmall ? 13 : 14,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _categoryButton(
            icon: Icons.timer_outlined,
            title: 'Working Hours',
            subtitle: 'Daily attendance goal & shift duration',
            isSmall: isSmall,
            onTap: () =>
                setState(() => _currentView = _SettingsView.workingHours),
          ),
          const SizedBox(height: 12),
          _categoryButton(
            icon: Icons.notifications_active_outlined,
            title: 'Reminders',
            subtitle: 'Check-in & leave-by alerts',
            isSmall: isSmall,
            onTap: () => setState(() => _currentView = _SettingsView.reminders),
          ),

          const SizedBox(height: 32),
          _signOutButton(isSmall),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildWorkingHoursView(
    double hPad,
    bool isSmall,
    double navBarHeight,
  ) {
    return SingleChildScrollView(
      key: const ValueKey('duration_view'),
      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, navBarHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSubHeader('WORKING HOURS', isSmall),
          const SizedBox(height: 24),

          _glassCard(
            isSmall: isSmall,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _cardHeader(
                  icon: Icons.timer_outlined,
                  title: 'Shift Duration',
                  subtitle: 'Target hours per day',
                  isSmall: isSmall,
                ),
                const SizedBox(height: 28),
                Center(
                  child: Column(
                    children: [
                      Text(
                        _formatHours(_sliderValue),
                        style: TextStyle(
                          fontSize: isSmall ? 52 : 64,
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                          letterSpacing: -2,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'PER DAY',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.black87,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    _pickTargetDuration();
                  },
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.black, width: 1.5),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_rounded, color: Colors.black, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'EDIT DURATION',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              _save();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              height: isSmall ? 56 : 64,
              decoration: BoxDecoration(
                color: _saved ? const Color(0xFF10B981) : Colors.black,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(
                  _saved ? 'SAVED!' : 'SAVE CHANGES',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildRemindersView(double hPad, bool isSmall, double navBarHeight) {
    return SingleChildScrollView(
      key: const ValueKey('reminders_view'),
      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, navBarHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSubHeader('REMINDERS', isSmall),
          const SizedBox(height: 24),

          _glassCard(
            isSmall: isSmall,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _cardHeader(
                        icon: Icons.notifications_outlined,
                        title: 'Check-in Reminder',
                        subtitle: 'Daily alert if you haven\'t checked in',
                        isSmall: isSmall,
                      ),
                    ),
                    _notifsLoaded
                        ? _Toggle(
                            value: _checkinEnabled,
                            onChanged: _onCheckinToggle,
                          )
                        : const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeInOut,
                  child: _checkinEnabled
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),
                            const Text(
                              'REMIND ME AT',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.black54,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.heavyImpact();
                                _pickCheckinTime();
                              },
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.black,
                                    width: 1.5,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      _fmtCheckinTime(),
                                      style: TextStyle(
                                        fontSize: isSmall ? 20 : 24,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.black,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const Spacer(),
                                    const Icon(
                                      Icons.edit_rounded,
                                      size: 16,
                                      color: Colors.black54,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _glassCard(
            isSmall: isSmall,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _cardHeader(
                        icon: Icons.exit_to_app_rounded,
                        title: 'Leave-By Reminder',
                        subtitle: 'Alert before your shift ends',
                        isSmall: isSmall,
                      ),
                    ),
                    _notifsLoaded
                        ? _Toggle(
                            value: _leaveByEnabled,
                            onChanged: _onLeaveByToggle,
                          )
                        : const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeInOut,
                  child: _leaveByEnabled
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),
                            const Text(
                              'NOTIFY ME',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.black54,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Builder(
                              builder: (context) {
                                Widget buildOffset(int offset) {
                                  final selected = _leaveByOffset == offset;
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.heavyImpact();
                                      _onLeaveByOffsetChanged(offset);
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? Colors.black
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.black,
                                          width: 1.5,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$offset min',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: selected
                                              ? Colors.white
                                              : Colors.black,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ),
                                  );
                                }

                                return Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: buildOffset(5)),
                                        const SizedBox(width: 8),
                                        Expanded(child: buildOffset(10)),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(child: buildOffset(15)),
                                        const SizedBox(width: 8),
                                        Expanded(child: buildOffset(30)),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _infoBox(
            isSmall: isSmall,
            text:
                'Notifications are scheduled locally on your device. The check-in reminder fires once daily. The leave-by reminder is set each time you check in.',
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  Widget _buildHeader(String over, String main, bool isSmall) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          over,
          style: TextStyle(
            fontSize: isSmall ? 11 : 12,
            color: Colors.black,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          main,
          style: TextStyle(
            fontSize: isSmall ? 22 : 26,
            fontWeight: FontWeight.w800,
            color: Colors.black,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildSubHeader(String title, bool isSmall) {
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _currentView = _SettingsView.main);
          },
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.black,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SETTINGS',
              style: TextStyle(
                fontSize: isSmall ? 10 : 11,
                color: Colors.black54,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: isSmall ? 18 : 22,
                fontWeight: FontWeight.w800,
                color: Colors.black,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _categoryButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSmall,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: _glassCard(
        isSmall: isSmall,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.black, size: 22),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: isSmall ? 15 : 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: isSmall ? 11 : 12,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.black26),
          ],
        ),
      ),
    );
  }

  Widget _signOutButton(bool isSmall) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        if (!_signingOut) _signOut();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        height: isSmall ? 56 : 62,
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black, width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black, offset: Offset(4, 4)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_signingOut)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            else ...[
              const Icon(Icons.logout_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(
                'SIGN OUT',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: isSmall ? 14 : 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Shared card builders ──────────────────────────────────────────────────

  Widget _glassCard({required Widget child, required bool isSmall}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.all(isSmall ? 18 : 24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.black, width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _infoBox({required bool isSmall, required String text}) {
    return Container(
      padding: EdgeInsets.all(isSmall ? 14 : 18),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black, width: 1.5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.black, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: isSmall ? 12 : 13,
                color: Colors.black87,
                fontWeight: FontWeight.bold,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardHeader({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isSmall,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.black, width: 1.5),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: Colors.black, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: isSmall ? 15 : 17,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: isSmall ? 11 : 12,
                  color: Colors.black54,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Brutalist toggle
// ─────────────────────────────────────────────────────────────────────────────

class _Toggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Toggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.heavyImpact();
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: 52,
        height: 30,
        decoration: BoxDecoration(
          color: value ? Colors.black : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.black, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: value ? Colors.white : Colors.black,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
