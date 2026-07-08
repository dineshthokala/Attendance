// ignore_for_file: deprecated_member_use

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import 'export_screen.dart';

// ── Reusable Glass Container ─────────────────────────────────────────────────
class _GlassContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _GlassContainer({required this.child, required this.padding});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.black, width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  Future<void> _showEditSheet(
    BuildContext context,
    AttendanceProvider provider,
    dynamic record,
  ) async {
    final recordDate = DateTime.parse(record.date);
    final currentIn = DateTime.parse(record.officeInTime);
    final currentOut = record.officeOutTime != null
        ? DateTime.parse(record.officeOutTime!)
        : null;

    TimeOfDay selectedInTime = TimeOfDay.fromDateTime(currentIn);
    TimeOfDay? selectedOutTime = currentOut != null
        ? TimeOfDay.fromDateTime(currentOut)
        : null;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _EditSheet(
          recordDate: recordDate,
          initialInTime: selectedInTime,
          initialOutTime: selectedOutTime,
          hasOutTime: currentOut != null,
          onSave: (newIn, newOut) async {
            final inDt = DateTime(
              recordDate.year,
              recordDate.month,
              recordDate.day,
              newIn.hour,
              newIn.minute,
            );
            DateTime? outDt;
            if (newOut != null) {
              outDt = DateTime(
                recordDate.year,
                recordDate.month,
                recordDate.day,
                newOut.hour,
                newOut.minute,
              );
            }
            try {
              await provider.updateRecordTimes(record.id!, inDt, outDt!);
              if (ctx.mounted) Navigator.pop(ctx);
            } catch (e) {
              // Handle error silently or with a snackbar
            }
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AttendanceProvider provider,
    int id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Colors.black, width: 2),
        ),
        title: const Text(
          'DELETE RECORD',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'This attendance record will be permanently removed.',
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
              'DELETE',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await provider.deleteRecord(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.055;
    final isSmall = size.width < 370;
    const navBarHeight = 68.0 + 32.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Consumer<AttendanceProvider>(
          builder: (context, provider, _) {
            return RefreshIndicator(
              onRefresh: () => provider.loadData(),
              color: Colors.black,
              backgroundColor: Colors.white,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // ── Header ─────────────────────────────────────────────
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'INSIGHTS',
                                      style: TextStyle(
                                        fontSize: isSmall ? 11 : 12,
                                        color: Colors.black,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2.5,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'Work Summary',
                                      style: TextStyle(
                                        fontSize: isSmall ? 22 : 26,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.black,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // ── Actions ─────────────────────────
                              Row(
                                children: [
                                  // Refresh Button
                                  _ActionButton(
                                    onTap: () {
                                      HapticFeedback.heavyImpact();
                                      provider.loadData();
                                    },
                                    icon: Icons.sync_rounded,
                                    isLoading: provider.isLoading,
                                    isSmall: isSmall,
                                  ),
                                  const SizedBox(width: 10),
                                  // Export Button
                                  _ActionButton(
                                    onTap: () {
                                      HapticFeedback.heavyImpact();
                                      final provider =
                                          Provider.of<AttendanceProvider>(
                                            context,
                                            listen: false,
                                          );
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              ChangeNotifierProvider.value(
                                                value: provider,
                                                child: const ExportScreen(),
                                              ),
                                        ),
                                      );
                                    },
                                    icon: Icons.file_download_outlined,
                                    label: 'EXPORT',
                                    isSmall: isSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (provider.isLoading)
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: hPad),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: const LinearProgressIndicator(
                                backgroundColor: Colors.transparent,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.black,
                                ),
                                minHeight: 2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPad,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            crossAxisSpacing: isSmall ? 10 : 14,
                            mainAxisSpacing: isSmall ? 10 : 14,
                            childAspectRatio: isSmall ? 1.35 : 1.25,
                            padding: EdgeInsets.zero,
                            children: [
                              _StatTile(
                                label: 'DAYS WORKED',
                                value: provider.totalDaysWorked.toString(),
                                icon: Icons.calendar_today_rounded,
                                isSmall: isSmall,
                              ),
                              _StatTile(
                                label: 'TOTAL TIME',
                                value: provider.totalHoursFormatted,
                                icon: Icons.access_time_rounded,
                                isSmall: isSmall,
                              ),
                              _StatTile(
                                label: 'AVG / DAY',
                                value: provider.averageHoursFormatted,
                                icon: Icons.analytics_rounded,
                                isSmall: isSmall,
                              ),
                              _StatTile(
                                label: 'SESSIONS',
                                value: provider.allRecords.length.toString(),
                                icon: Icons.history_rounded,
                                isSmall: isSmall,
                              ),
                            ],
                          ),
                          SizedBox(height: isSmall ? 10 : 14),
                          _OvertimeCard(
                            overtimeFormatted: provider.totalOvertimeFormatted,
                            overtimeHours: provider.totalOvertimeHours,
                            isSmall: isSmall,
                          ),
                        ],
                      ),
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 12),
                      child: Row(
                        children: [
                          Text(
                            'History',
                            style: TextStyle(
                              fontSize: isSmall ? 17 : 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.black,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${provider.allRecords.length}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (provider.allRecords.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: hPad,
                          vertical: size.height * 0.1,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              provider.isLoading
                                  ? Icons.cloud_download_rounded
                                  : Icons.history_toggle_off_rounded,
                              size: isSmall ? 48 : 60,
                              color: Colors.black26,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              provider.isLoading
                                  ? 'FETCHING DATA...'
                                  : 'NO RECORDS YET',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: isSmall ? 13 : 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (!provider.isLoading) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Try clicking the sync button to refresh.',
                                style: TextStyle(
                                  color: Colors.black38,
                                  fontSize: isSmall ? 11 : 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final record = provider.allRecords[index];
                        final inTime = DateFormat(
                          'hh:mm a',
                        ).format(DateTime.parse(record.officeInTime));
                        final outTime = record.officeOutTime != null
                            ? DateFormat(
                                'hh:mm a',
                              ).format(DateTime.parse(record.officeOutTime!))
                            : null;
                        final durationStr = record.totalHours != null
                            ? AttendanceProvider.formatDuration(
                                record.totalHours! * 60,
                              )
                            : null;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _HistoryCard(
                            record: record,
                            inTime: inTime,
                            outTime: outTime,
                            durationStr: durationStr,
                            isSmall: isSmall,
                            onEdit: () =>
                                _showEditSheet(context, provider, record),
                            onDelete: () =>
                                _confirmDelete(context, provider, record.id!),
                          ),
                        );
                      }, childCount: provider.allRecords.length),
                    ),
                  ),

                  SliverToBoxAdapter(child: SizedBox(height: navBarHeight)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
class _EditSheet extends StatefulWidget {
  final DateTime recordDate;
  final TimeOfDay initialInTime;
  final TimeOfDay? initialOutTime;
  final bool hasOutTime;
  final Future<void> Function(TimeOfDay newIn, TimeOfDay? newOut) onSave;

  const _EditSheet({
    required this.recordDate,
    required this.initialInTime,
    required this.initialOutTime,
    required this.hasOutTime,
    required this.onSave,
  });

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late TimeOfDay _inTime;
  TimeOfDay? _outTime;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _inTime = widget.initialInTime;
    _outTime = widget.initialOutTime;
  }

  Future<void> _pickTime({required bool isCheckIn}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isCheckIn ? _inTime : (_outTime ?? TimeOfDay.now()),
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
    if (picked == null) return;
    setState(() {
      if (isCheckIn) {
        _inTime = picked;
      } else {
        _outTime = picked;
      }
    });
  }

  String _fmt(TimeOfDay t) {
    final dt = DateTime(2000, 1, 1, t.hour, t.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad =
        MediaQuery.of(context).viewInsets.bottom +
        MediaQuery.of(context).padding.bottom;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black, width: 2),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            DateFormat('EEEE, MMMM d').format(widget.recordDate).toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              color: Colors.black,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'EDIT TIMES',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 24),

          _TimePickerRow(
            label: 'CHECK IN',
            icon: Icons.login_rounded,
            time: _fmt(_inTime),
            onTap: () => _pickTime(isCheckIn: true),
          ),
          const SizedBox(height: 12),
          _TimePickerRow(
            label: 'CHECK OUT',
            icon: Icons.logout_rounded,
            time: _outTime != null ? _fmt(_outTime!) : 'NOT SET',
            isOptional: !widget.hasOutTime,
            onTap: () => _pickTime(isCheckIn: false),
          ),
          const SizedBox(height: 28),

          SizedBox(
            width: double.infinity,
            height: 56,
            child: GestureDetector(
              onTap: _isSaving
                  ? null
                  : () async {
                      HapticFeedback.heavyImpact();
                      setState(() => _isSaving = true);
                      await widget.onSave(_inTime, _outTime);
                      if (mounted) setState(() => _isSaving = false);
                    },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, offset: Offset(0, 6)),
                  ],
                ),
                child: Center(
                  child: _isSaving
                      ? const CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        )
                      : const Text(
                          'SAVE CHANGES',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimePickerRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final String time;
  final VoidCallback onTap;
  final bool isOptional;

  const _TimePickerRow({
    required this.label,
    required this.icon,
    required this.time,
    required this.onTap,
    this.isOptional = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.heavyImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.black, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.black),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.black, size: 16),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.black54,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  time,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: isOptional && time == 'NOT SET'
                        ? Colors.black38
                        : Colors.black,
                  ),
                ),
              ],
            ),
            const Spacer(),
            const Icon(Icons.edit_rounded, color: Colors.black, size: 18),
          ],
        ),
      ),
    );
  }
}

class _OvertimeCard extends StatelessWidget {
  final String overtimeFormatted;
  final double overtimeHours;
  final bool isSmall;

  const _OvertimeCard({
    required this.overtimeFormatted,
    required this.overtimeHours,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasOvertime = overtimeHours > 0;

    return _GlassContainer(
      padding: EdgeInsets.all(isSmall ? 16 : 20),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(isSmall ? 10 : 13),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black, width: 1.5),
              borderRadius: BorderRadius.circular(14),
              color: hasOvertime ? Colors.black : Colors.transparent,
            ),
            child: Icon(
              hasOvertime ? Icons.bolt_rounded : Icons.verified_rounded,
              color: hasOvertime ? Colors.white : Colors.black,
              size: isSmall ? 22 : 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TOTAL OVERTIME',
                  style: TextStyle(
                    fontSize: isSmall ? 10 : 11,
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasOvertime ? "Extra time logged" : 'No overtime logged',
                  style: TextStyle(
                    fontSize: isSmall ? 11 : 12,
                    color: Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            hasOvertime ? overtimeFormatted : '—',
            style: TextStyle(
              fontSize: isSmall ? 22 : 26,
              fontWeight: FontWeight.w900,
              color: Colors.black,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool isSmall;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassContainer(
      padding: EdgeInsets.all(isSmall ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: Colors.black, size: isSmall ? 18 : 22),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: isSmall ? 18 : 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: isSmall ? 10 : 11,
                  color: Colors.black54,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final dynamic record;
  final String inTime;
  final String? outTime;
  final String? durationStr;
  final bool isSmall;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _HistoryCard({
    required this.record,
    required this.inTime,
    required this.outTime,
    required this.durationStr,
    required this.isSmall,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(record.date);
    final isPending = outTime == null;

    return _GlassContainer(
      padding: EdgeInsets.all(isSmall ? 14 : 16),
      child: Row(
        children: [
          Container(
            width: isSmall ? 46 : 54,
            padding: EdgeInsets.symmetric(vertical: isSmall ? 8 : 10),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black, width: 1.5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  DateFormat('d').format(date),
                  style: TextStyle(
                    fontSize: isSmall ? 20 : 24,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  DateFormat('MMM').format(date).toUpperCase(),
                  style: TextStyle(
                    fontSize: isSmall ? 9 : 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEEE').format(date).toUpperCase(),
                  style: TextStyle(
                    fontSize: isSmall ? 13 : 15,
                    fontWeight: FontWeight.w900,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    _TimeChip(
                      icon: Icons.login_rounded,
                      label: inTime,
                      isSmall: isSmall,
                    ),
                    _TimeChip(
                      icon: Icons.logout_rounded,
                      label: outTime ?? 'PENDING',
                      isSmall: isSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isSmall ? 8 : 10,
                  vertical: isSmall ? 5 : 6,
                ),
                decoration: BoxDecoration(
                  color: isPending ? Colors.transparent : Colors.black,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.black, width: 1.5),
                ),
                child: Text(
                  durationStr ?? 'ACTIVE',
                  style: TextStyle(
                    color: isPending ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: isSmall ? 11 : 13,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.heavyImpact();
                      onEdit();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black, width: 1.5),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.edit_rounded,
                        color: Colors.black,
                        size: isSmall ? 14 : 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.heavyImpact();
                      onDelete();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black, width: 1.5),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.black,
                        size: isSmall ? 14 : 16,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSmall;

  const _TimeChip({
    required this.icon,
    required this.label,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: isSmall ? 11 : 13, color: Colors.black),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.black87,
            fontSize: isSmall ? 11 : 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final VoidCallback onTap;
  final IconData icon;
  final String? label;
  final bool isLoading;
  final bool isSmall;

  const _ActionButton({
    required this.onTap,
    required this.icon,
    this.label,
    this.isLoading = false,
    this.isSmall = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading
          ? null
          : () {
              HapticFeedback.heavyImpact();
              onTap();
            },
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: label != null ? 14 : 10,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.black, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.black.withValues(alpha: 0.5),
                ),
              )
            else
              Icon(icon, size: 16, color: Colors.black),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(
                label!,
                style: TextStyle(
                  fontSize: isSmall ? 11 : 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
