import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../providers/notification_provider.dart';
import 'notification_screen.dart';

// ── Design Tokens ─────────────────────────────────────────────────────────────
const _kBlack = Color(0xFF0A0A0A);
const _kWhite = Colors.white;
const _kBorder = BorderSide(color: _kBlack, width: 1.5);
const _kMuted = Color(0xFF6B7280);
const _kRadius = 12.0;

// ── Base Card ─────────────────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _Card({required this.child, required this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _kWhite,
        borderRadius: BorderRadius.circular(_kRadius),
        border: Border.all(color: _kBlack, width: 1.5),
      ),
      child: child,
    );
  }
}

// ── Screen ────────────────────────────────────────────────────────────────────
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _handleManualEntry(BuildContext context, bool isCheckIn) async {
    final provider = Provider.of<AttendanceProvider>(context, listen: false);

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _kBlack,
            onPrimary: _kWhite,
            surface: _kWhite,
            onSurface: _kBlack,
          ),
        ),
        child: child!,
      ),
    );

    if (picked == null || !context.mounted) return;

    final now = DateTime.now();
    final manual = DateTime(
      now.year,
      now.month,
      now.day,
      picked.hour,
      picked.minute,
    );

    try {
      if (isCheckIn) {
        await provider.officeIn(manualTime: manual);
        if (context.mounted) _snack(context, 'Manual check-in recorded');
      } else {
        await provider.officeOut(manualTime: manual);
        if (context.mounted) _snack(context, 'Manual check-out recorded');
      }
    } catch (e) {
      if (context.mounted) {
        _snack(context, e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            color: _kWhite,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        backgroundColor: _kBlack,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_kRadius),
        ),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.055;
    final isSmall = size.width < 370;
    const navBarHeight = 68.0 + 32.0;

    return Scaffold(
      backgroundColor: _kWhite,
      body: SafeArea(
        bottom: false,
        child: Consumer<AttendanceProvider>(
          builder: (context, provider, _) {
            final record = provider.todayRecord;
            final isActive = record != null && record.officeOutTime == null;

            final DateTime? inTime = record != null
                ? DateTime.parse(record.officeInTime)
                : null;
            final double wh = provider.workingHours;
            final DateTime? leaveBy = inTime?.add(
              Duration(
                hours: wh.toInt(),
                minutes: ((wh - wh.toInt()) * 60).round(),
              ),
            );
            final DateTime? outTime = record?.officeOutTime != null
                ? DateTime.parse(record!.officeOutTime!)
                : null;

            final fmt = DateFormat('hh:mm a');

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ─────────────────────────────────────────────────
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad, 28, hPad, 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat(
                                'EEEE',
                              ).format(DateTime.now()).toUpperCase(),
                              style: TextStyle(
                                fontSize: isSmall ? 10 : 11,
                                color: _kMuted,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              DateFormat('MMMM d, yyyy').format(DateTime.now()),
                              style: TextStyle(
                                fontSize: isSmall ? 19 : 22,
                                fontWeight: FontWeight.w700,
                                color: _kBlack,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _NotificationBell(isSmall: isSmall),
                      const SizedBox(width: 10),
                      _StatusBadge(isActive: isActive, isDone: outTime != null),
                    ],
                  ),
                ),

                // ── Divider ─────────────────────────────────────────────────
                Container(height: 1, color: _kBlack.withValues(alpha: 0.08)),

                // ── Scrollable body ─────────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(hPad, 24, hPad, navBarHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Time row
                        Row(
                          children: [
                            Expanded(
                              child: _TimeCard(
                                label: 'CHECK IN',
                                time: inTime != null
                                    ? fmt.format(inTime)
                                    : '--:-- --',
                                icon: Icons.login_rounded,
                                isActive: inTime != null,
                                isBlinking: isActive,
                                isSmall: isSmall,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: outTime != null
                                  ? _TimeCard(
                                      label: 'CHECKED OUT',
                                      time: fmt.format(outTime),
                                      icon: Icons.logout_rounded,
                                      isActive: true,
                                      isSmall: isSmall,
                                    )
                                  : _TimeCard(
                                      label: 'LEAVE BY',
                                      time: leaveBy != null
                                          ? fmt.format(leaveBy)
                                          : '--:-- --',
                                      icon: Icons.schedule_rounded,
                                      isActive: leaveBy != null,
                                      isSmall: isSmall,
                                    ),
                            ),
                          ],
                        ),

                        if (inTime != null) ...[
                          const SizedBox(height: 12),
                          _DurationCard(
                            inTime: inTime,
                            outTime: outTime,
                            leaveBy: leaveBy!,
                            targetLabel: provider.shiftTargetLabel,
                            isSmall: isSmall,
                          ),
                        ],

                        SizedBox(height: inTime != null ? 24 : 16),

                        // ── Primary action ─────────────────────────────────
                        _PrimaryButton(
                          isActive: isActive,
                          isSmall: isSmall,
                          onTap: () async {
                            debugPrint('--- PRIMARY BUTTON TAPPED ---');
                            debugPrint('isActive state: $isActive');
                            debugPrint('Current time: ${DateTime.now()}');
                            try {
                              if (isActive) {
                                debugPrint('Calling provider.officeOut()...');
                                await provider.officeOut();
                                debugPrint(
                                  'provider.officeOut() completed successfully.',
                                );
                                if (context.mounted) {
                                  _snack(context, 'Checked out');
                                }
                              } else {
                                debugPrint('Calling provider.officeIn()...');
                                await provider.officeIn();
                                debugPrint(
                                  'provider.officeIn() completed successfully.',
                                );
                                if (context.mounted) {
                                  _snack(context, 'Checked in');
                                }
                              }
                            } catch (e, st) {
                              debugPrint('ERROR in Primary Button: $e');
                              debugPrint('Stacktrace: $st');
                              if (context.mounted) _snack(context, 'Error: $e');
                            }
                          },
                        ),
                        const SizedBox(height: 10),

                        // ── Manual entry ───────────────────────────────────
                        _SecondaryButton(
                          label: 'MANUAL ENTRY',
                          icon: Icons.access_time_rounded,
                          isSmall: isSmall,
                          onTap: () {
                            debugPrint('--- MANUAL ENTRY BUTTON TAPPED ---');
                            debugPrint('Passing isCheckIn: ${!isActive}');
                            _handleManualEntry(context, !isActive);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sub-widgets
// ─────────────────────────────────────────────────────────────────────────────

class _StatusBadge extends StatefulWidget {
  final bool isActive;
  final bool isDone;
  const _StatusBadge({required this.isActive, required this.isDone});

  @override
  State<_StatusBadge> createState() => _StatusBadgeState();
}

class _StatusBadgeState extends State<_StatusBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.isActive
        ? 'ACTIVE'
        : widget.isDone
        ? 'DONE'
        : 'IDLE';
    final filled = widget.isActive;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: filled ? _kBlack : _kWhite,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _kBlack, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final green = const Color(0xFF22C55E);
              return Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: widget.isActive
                      ? Color.lerp(
                          green,
                          green.withValues(alpha: 0.5),
                          _pulse.value,
                        )
                      : (widget.isDone ? _kBlack : _kMuted),
                  shape: BoxShape.circle,
                  boxShadow: widget.isActive
                      ? [
                          BoxShadow(
                            color: green.withValues(alpha: 0.4 * _pulse.value),
                            blurRadius: 4,
                            spreadRadius: 1,
                          ),
                        ]
                      : [],
                ),
              );
            },
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: filled ? _kWhite : _kBlack,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeCard extends StatefulWidget {
  final String label;
  final String time;
  final IconData icon;
  final bool isActive;
  final bool isSmall;
  final bool isBlinking;
  final String? badge;

  const _TimeCard({
    required this.label,
    required this.time,
    required this.icon,
    required this.isActive,
    this.isBlinking = false,
    this.isSmall = false,
    this.badge,
  });

  @override
  State<_TimeCard> createState() => _TimeCardState();
}

class _TimeCardState extends State<_TimeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (widget.isBlinking) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _TimeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isBlinking && !oldWidget.isBlinking) {
      _controller.repeat(reverse: true);
    } else if (!widget.isBlinking && oldWidget.isBlinking) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _Card(
      padding: EdgeInsets.all(widget.isSmall ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final showGreen = widget.isBlinking;
                  final glowColor = const Color(0xFF22C55E);

                  return Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: showGreen
                          ? Color.lerp(
                              glowColor,
                              glowColor.withValues(alpha: 0.7),
                              _controller.value,
                            )
                          : (widget.isActive ? _kBlack : Colors.transparent),
                      border: Border.all(
                        color: showGreen
                            ? glowColor.withValues(alpha: 0.5)
                            : _kBlack,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: showGreen
                          ? [
                              BoxShadow(
                                color: glowColor.withValues(
                                  alpha: 0.4 * _controller.value,
                                ),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : [],
                    ),
                    child: Icon(
                      widget.icon,
                      color: (showGreen || widget.isActive) ? _kWhite : _kBlack,
                      size: widget.isSmall ? 13 : 15,
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: widget.isSmall ? 9 : 10,
                    color: _kMuted,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            widget.time,
            style: TextStyle(
              fontSize: widget.isSmall ? 17 : 21,
              fontWeight: FontWeight.w700,
              color: widget.isActive ? _kBlack : _kMuted,
              letterSpacing: -0.5,
            ),
          ),
          if (widget.badge != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                border: const Border.fromBorderSide(_kBorder),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                widget.badge!,
                style: const TextStyle(
                  fontSize: 9,
                  color: _kBlack,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DurationCard extends StatefulWidget {
  final DateTime inTime;
  final DateTime? outTime;
  final DateTime leaveBy;
  final String targetLabel;
  final bool isSmall;

  const _DurationCard({
    required this.inTime,
    required this.outTime,
    required this.leaveBy,
    required this.targetLabel,
    this.isSmall = false,
  });

  @override
  State<_DurationCard> createState() => _DurationCardState();
}

class _DurationCardState extends State<_DurationCard>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    if (widget.outTime == null) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(covariant _DurationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.outTime == null && oldWidget.outTime != null) {
      _startTimer();
    } else if (widget.outTime != null && oldWidget.outTime == null) {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reference = widget.outTime ?? DateTime.now();
    final worked = reference.difference(widget.inTime);
    final total = widget.leaveBy.difference(widget.inTime);
    final progress = (worked.inSeconds / total.inSeconds).clamp(0.0, 1.0);
    final workedStr = AttendanceProvider.formatDurationFromMinutes(
      worked.inMinutes,
    );

    final isDone = widget.outTime != null;
    final isOvertime = !isDone && DateTime.now().isAfter(widget.leaveBy);
    final statusLabel = isDone
        ? 'COMPLETED'
        : isOvertime
        ? 'OVERTIME'
        : 'IN PROGRESS';

    return _Card(
      padding: EdgeInsets.all(widget.isSmall ? 16 : 20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!isDone)
                        AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, child) {
                            return Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF22C55E).withValues(
                                  alpha: 0.5 + (0.5 * _pulseController.value),
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF22C55E).withValues(
                                      alpha: 0.4 * _pulseController.value,
                                    ),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: widget.isSmall ? 10 : 11,
                          color: _kMuted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'TARGET: ${widget.targetLabel}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: _kMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                workedStr,
                style: TextStyle(
                  fontSize: widget.isSmall ? 28 : 34,
                  fontWeight: FontWeight.w700,
                  color: _kBlack,
                  letterSpacing: -1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Progress bar
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: _kBlack.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: _kBlack.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                widthFactor: progress,
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOut,
                child: Container(
                  decoration: BoxDecoration(
                    color: _kBlack,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '0h',
                style: TextStyle(
                  fontSize: 10,
                  color: _kMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                widget.targetLabel,
                style: TextStyle(
                  fontSize: 10,
                  color: _kMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final bool isActive;
  final bool isSmall;
  final VoidCallback onTap;

  const _PrimaryButton({
    required this.isActive,
    required this.isSmall,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: Container(
        width: double.infinity,
        height: isSmall ? 56 : 64,
        decoration: BoxDecoration(
          color: _kBlack,
          borderRadius: BorderRadius.circular(_kRadius),
          border: Border.all(color: _kBlack, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? Icons.logout_rounded : Icons.login_rounded,
              color: _kWhite,
              size: isSmall ? 19 : 21,
            ),
            const SizedBox(width: 10),
            Text(
              isActive ? 'CHECK OUT' : 'CHECK IN',
              style: TextStyle(
                color: _kWhite,
                fontSize: isSmall ? 14 : 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSmall;
  final VoidCallback onTap;

  const _SecondaryButton({
    required this.label,
    required this.icon,
    required this.isSmall,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.heavyImpact();
        onTap();
      },
      child: Container(
        width: double.infinity,
        height: isSmall ? 48 : 54,
        decoration: BoxDecoration(
          color: _kWhite,
          borderRadius: BorderRadius.circular(_kRadius),
          border: Border.all(color: _kBlack, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: _kBlack, size: isSmall ? 17 : 19),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: _kBlack,
                fontSize: isSmall ? 12 : 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Notification Bell ─────────────────────────────────────────────────────────

class _NotificationBell extends StatelessWidget {
  final bool isSmall;
  const _NotificationBell({required this.isSmall});

  @override
  Widget build(BuildContext context) {
    return Consumer<NotificationProvider>(
      builder: (context, provider, _) {
        final unread = provider.unreadCount;
        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChangeNotifierProvider.value(
                  value: NotificationProvider.instance,
                  child: const NotificationScreen(),
                ),
              ),
            );
          },
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border.all(color: _kBlack, width: 1.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    unread > 0
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_outlined,
                    color: _kBlack,
                    size: isSmall ? 18 : 20,
                  ),
                ),
                if (unread > 0)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Center(
                        child: Text(
                          unread > 9 ? '9+' : '$unread',
                          style: const TextStyle(
                            color: _kWhite,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
