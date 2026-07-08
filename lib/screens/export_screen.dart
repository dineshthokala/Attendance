// ignore_for_file: deprecated_member_use

import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:excel/excel.dart' hide Border;
import '../providers/attendance_provider.dart';
import '../models/attendance_record.dart';

// ── Date range presets ────────────────────────────────────────────────────────

enum _Preset { week, days15, month, months3, custom }

extension _PresetExt on _Preset {
  String get label {
    switch (this) {
      case _Preset.week:
        return '7 Days';
      case _Preset.days15:
        return '15 Days';
      case _Preset.month:
        return '1 Month';
      case _Preset.months3:
        return '3 Months';
      case _Preset.custom:
        return 'Custom';
    }
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  _Preset _preset = _Preset.month;
  DateTime? _customFrom;
  DateTime? _customTo;
  bool _exportingCsv = false;
  bool _exportingExcel = false;

  // ── Date range helpers ──────────────────────────────────────────────────────

  ({DateTime from, DateTime to}) get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_preset) {
      case _Preset.week:
        return (from: today.subtract(const Duration(days: 6)), to: today);
      case _Preset.days15:
        return (from: today.subtract(const Duration(days: 14)), to: today);
      case _Preset.month:
        return (from: today.subtract(const Duration(days: 29)), to: today);
      case _Preset.months3:
        return (from: today.subtract(const Duration(days: 89)), to: today);
      case _Preset.custom:
        final now2 = DateTime.now();
        final t = DateTime(now2.year, now2.month, now2.day);
        return (
          from: _customFrom ?? t.subtract(const Duration(days: 29)),
          to: _customTo ?? t,
        );
    }
  }

  List<AttendanceRecord> _filtered(List<AttendanceRecord> all) {
    final r = _range;
    return all.where((rec) {
      final d = DateTime.parse(rec.date);
      return !d.isBefore(r.from) && !d.isAfter(r.to);
    }).toList();
  }

  // ── Date picker ─────────────────────────────────────────────────────────────

  Future<void> _pickDate(bool isFrom) async {
    final now = DateTime.now();
    final initial = isFrom
        ? (_customFrom ?? now.subtract(const Duration(days: 29)))
        : (_customTo ?? now);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: now,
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
      if (isFrom) {
        _customFrom = picked;
      } else {
        _customTo = picked;
      }
    });
  }

  // ── Export logic ────────────────────────────────────────────────────────────

  Future<void> _exportCsv(List<AttendanceRecord> records) async {
    final buffer = StringBuffer();
    buffer.writeln('Date,Day,Check In,Check Out,Hours,Duration');

    for (final r in records) {
      final date = DateTime.parse(r.date);
      final day = DateFormat('EEEE').format(date);
      final inTime = DateFormat(
        'hh:mm a',
      ).format(DateTime.parse(r.officeInTime));
      final outTime = r.officeOutTime != null
          ? DateFormat('hh:mm a').format(DateTime.parse(r.officeOutTime!))
          : '';
      final hrs = r.totalHours?.toStringAsFixed(2) ?? '';
      final dur = r.totalHours != null
          ? AttendanceProvider.formatDuration(r.totalHours! * 60)
          : 'Pending';
      buffer.writeln('${r.date},$day,"$inTime","$outTime",$hrs,$dur');
    }

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/attendance_${DateTime.now().millisecondsSinceEpoch}.csv',
    );
    await file.writeAsString(buffer.toString());
    await Share.shareXFiles([XFile(file.path)], subject: 'Attendance Report');
  }

  Future<void> _exportExcel(List<AttendanceRecord> records) async {
    final workbook = Excel.createExcel();

    // Remove the auto-created default sheet
    workbook.delete('Sheet1');

    final sheet = workbook['Attendance'];

    // Header row
    const headers = [
      'Date',
      'Day',
      'Check In',
      'Check Out',
      'Hours',
      'Duration',
    ];
    for (var i = 0; i < headers.length; i++) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0),
      );
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle = CellStyle(bold: true);
    }

    // Data rows
    for (var row = 0; row < records.length; row++) {
      final r = records[row];
      final date = DateTime.parse(r.date);
      final values = [
        r.date,
        DateFormat('EEEE').format(date),
        DateFormat('hh:mm a').format(DateTime.parse(r.officeInTime)),
        r.officeOutTime != null
            ? DateFormat('hh:mm a').format(DateTime.parse(r.officeOutTime!))
            : '',
        r.totalHours?.toStringAsFixed(2) ?? '',
        r.totalHours != null
            ? AttendanceProvider.formatDuration(r.totalHours! * 60)
            : 'Pending',
      ];
      for (var col = 0; col < values.length; col++) {
        sheet
            .cell(
              CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row + 1),
            )
            .value = TextCellValue(
          values[col],
        );
      }
    }

    final bytes = workbook.encode();
    if (bytes == null) throw Exception('Failed to encode Excel file');

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/attendance_${DateTime.now().millisecondsSinceEpoch}.xlsx',
    );
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)], subject: 'Attendance Report');
  }

  Future<void> _doExport(bool isExcel) async {
    final provider = Provider.of<AttendanceProvider>(context, listen: false);
    final records = _filtered(provider.allRecords);

    if (records.isEmpty) {
      _snack('No records found in this date range.');
      return;
    }

    setState(() {
      if (isExcel) {
        _exportingExcel = true;
      } else {
        _exportingCsv = true;
      }
    });

    try {
      if (isExcel) {
        await _exportExcel(records);
      } else {
        await _exportCsv(records);
      }
    } catch (e) {
      if (mounted) _snack('Export failed: $e');
    } finally {
      if (mounted) {
        setState(() {
          _exportingCsv = false;
          _exportingExcel = false;
        });
      }
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.black,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white),
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AttendanceProvider>(context);
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.055;
    final isSmall = size.width < 370;
    final records = _filtered(provider.allRecords);
    final r = _range;
    final dateFmt = DateFormat('MMM d, yyyy');

    return Scaffold(
      backgroundColor: const Color(0xFFEAEAEA),
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ────────────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.heavyImpact();
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black, width: 1.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.black,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'EXPORT',
                          style: TextStyle(
                            fontSize: isSmall ? 11 : 12,
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.5,
                          ),
                        ),
                        Text(
                          'Data Export',
                          style: TextStyle(
                            fontSize: isSmall ? 20 : 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Body ──────────────────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Range preset chips ───────────────────────────────
                    _GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'DATE RANGE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: Colors.black,
                              letterSpacing: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Builder(
                            builder: (context) {
                              Widget buildPreset(_Preset p) {
                                final selected = p == _preset;
                                return GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _preset = p);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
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
                                      p.label,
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
                                      Expanded(
                                        child: buildPreset(_Preset.week),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: buildPreset(_Preset.days15),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: buildPreset(_Preset.month),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: buildPreset(_Preset.months3),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: buildPreset(_Preset.custom),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),

                          // ── Custom date pickers ────────────────────────
                          if (_preset == _Preset.custom) ...[
                            const SizedBox(height: 20),
                            const Text(
                              'SELECT RANGE',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.black54,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _DateButton(
                                    label: 'FROM',
                                    date: _customFrom != null
                                        ? dateFmt.format(_customFrom!)
                                        : 'Select date',
                                    onTap: () {
                                      HapticFeedback.heavyImpact();
                                      _pickDate(true);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _DateButton(
                                    label: 'TO',
                                    date: _customTo != null
                                        ? dateFmt.format(_customTo!)
                                        : 'Select date',
                                    onTap: () {
                                      HapticFeedback.heavyImpact();
                                      _pickDate(false);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Period summary + record count ────────────────────
                    _GlassCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'PERIOD',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  dateFmt.format(r.from),
                                  style: TextStyle(
                                    fontSize: isSmall ? 13 : 14,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.black,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  children: [
                                    Container(
                                      width: 16,
                                      height: 1.5,
                                      color: Colors.black54,
                                      margin: const EdgeInsets.only(right: 6),
                                    ),
                                    Text(
                                      dateFmt.format(r.to),
                                      style: TextStyle(
                                        fontSize: isSmall ? 13 : 14,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${records.length}',
                                  style: TextStyle(
                                    fontSize: isSmall ? 28 : 32,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text(
                                  'RECORDS',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Preview table ────────────────────────────────────
                    if (records.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PREVIEW',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.black,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const _PreviewRow(
                              date: 'DATE',
                              day: 'DAY',
                              inT: 'IN',
                              outT: 'OUT',
                              dur: 'DUR',
                              isHeader: true,
                            ),
                            const SizedBox(height: 6),
                            ...records.take(5).map((rec) {
                              final d = DateTime.parse(rec.date);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: _PreviewRow(
                                  date: DateFormat('d MMM').format(d),
                                  day: DateFormat('EEE').format(d),
                                  inT: DateFormat(
                                    'hh:mm a',
                                  ).format(DateTime.parse(rec.officeInTime)),
                                  outT: rec.officeOutTime != null
                                      ? DateFormat('hh:mm a').format(
                                          DateTime.parse(rec.officeOutTime!),
                                        )
                                      : '—',
                                  dur: rec.totalHours != null
                                      ? AttendanceProvider.formatDuration(
                                          rec.totalHours! * 60,
                                        )
                                      : '—',
                                ),
                              );
                            }),
                            if (records.length > 5) ...[
                              const SizedBox(height: 6),
                              Center(
                                child: Text(
                                  '+ ${records.length - 5} more records',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 28),

                    // ── Export buttons ───────────────────────────────────
                    Text(
                      'EXPORT AS',
                      style: TextStyle(
                        fontSize: isSmall ? 10 : 11,
                        color: Colors.black54,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _ExportButton(
                            label: 'CSV',
                            icon: Icons.table_rows_rounded,
                            subtitle: '.csv file',
                            isLoading: _exportingCsv,
                            disabled: records.isEmpty,
                            inverted: false,
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              _doExport(false);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ExportButton(
                            label: 'EXCEL',
                            icon: Icons.grid_on_rounded,
                            subtitle: '.xlsx file',
                            isLoading: _exportingExcel,
                            disabled: records.isEmpty,
                            inverted: true,
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              _doExport(true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared glass card
// ─────────────────────────────────────────────────────────────────────────────

class _GlassCard extends StatelessWidget {
  final Widget child;
  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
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

// ─────────────────────────────────────────────────────────────────────────────
// Date picker button
// ─────────────────────────────────────────────────────────────────────────────

class _DateButton extends StatelessWidget {
  final String label;
  final String date;
  final VoidCallback onTap;

  const _DateButton({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isPlaceholder = date == 'Select date';
    return GestureDetector(
      onTap: () {
        HapticFeedback.heavyImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black, width: 1.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                color: Colors.black54,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    date,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isPlaceholder ? Colors.black38 : Colors.black,
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_month_rounded,
                  size: 14,
                  color: Colors.black,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Preview table row
// ─────────────────────────────────────────────────────────────────────────────

class _PreviewRow extends StatelessWidget {
  final String date, day, inT, outT, dur;
  final bool isHeader;

  const _PreviewRow({
    required this.date,
    required this.day,
    required this.inT,
    required this.outT,
    required this.dur,
    this.isHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: isHeader ? 9 : 12,
      fontWeight: isHeader ? FontWeight.w900 : FontWeight.w700,
      color: isHeader ? Colors.black54 : Colors.black87,
      letterSpacing: isHeader ? 0.5 : 0,
    );
    return Row(
      children: [
        SizedBox(width: 52, child: Text(date, style: style)),
        SizedBox(width: 36, child: Text(day, style: style)),
        Expanded(
          child: Text(inT, style: style, overflow: TextOverflow.ellipsis),
        ),
        Expanded(
          child: Text(outT, style: style, overflow: TextOverflow.ellipsis),
        ),
        SizedBox(
          width: 42,
          child: Text(dur, style: style, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Export action button
// ─────────────────────────────────────────────────────────────────────────────

class _ExportButton extends StatelessWidget {
  final String label, subtitle;
  final IconData icon;
  final bool isLoading, inverted, disabled;
  final VoidCallback onTap;

  const _ExportButton({
    required this.label,
    required this.icon,
    required this.subtitle,
    required this.isLoading,
    required this.inverted,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = inverted ? Colors.black : Colors.white;
    final fg = inverted ? Colors.white : Colors.black;

    return GestureDetector(
      onTap: (isLoading || disabled) ? null : onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: disabled ? 0.4 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.black, width: 2),
            boxShadow: const [
              BoxShadow(color: Colors.black, offset: Offset(4, 4)),
            ],
          ),
          child: isLoading
              ? Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: fg,
                    ),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: fg, size: 28),
                    const SizedBox(height: 10),
                    Text(
                      label,
                      style: TextStyle(
                        color: fg,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: fg.withOpacity(0.55),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
