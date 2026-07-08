// ignore_for_file: deprecated_member_use

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/notification_model.dart';
import '../providers/notification_provider.dart';

// ── Design Tokens ─────────────────────────────────────────────────────────────
const _kBlack = Color(0xFF0A0A0A);
const _kWhite = Colors.white;
const _kMuted = Color(0xFF6B7280);

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final hPad = size.width * 0.055;
    final isSmall = size.width < 370;

    return Scaffold(
      backgroundColor: _kWhite,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ───────────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _kBlack.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: _kBlack,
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
                          'NOTIFICATIONS',
                          style: TextStyle(
                            fontSize: isSmall ? 10 : 11,
                            color: _kMuted,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Activity',
                          style: TextStyle(
                            fontSize: isSmall ? 20 : 24,
                            fontWeight: FontWeight.w800,
                            color: _kBlack,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Consumer<NotificationProvider>(
                    builder: (context, provider, _) {
                      if (provider.notifications.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (provider.unreadCount > 0)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                provider.markAllRead();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  border:
                                      Border.all(color: _kBlack, width: 1.5),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'READ ALL',
                                  style: TextStyle(
                                    fontSize: isSmall ? 10 : 11,
                                    fontWeight: FontWeight.w900,
                                    color: _kBlack,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.heavyImpact();
                              provider.clearAll();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _kBlack.withOpacity(0.05),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.delete_outline_rounded,
                                color: _kBlack,
                                size: 18,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            Container(height: 1, color: _kBlack.withValues(alpha: 0.08)),

            // ── Body ─────────────────────────────────────────────────────
            Expanded(
              child: Consumer<NotificationProvider>(
                builder: (context, provider, _) {
                  if (provider.notifications.isEmpty) {
                    return _EmptyState(isSmall: isSmall);
                  }
                  return ListView.builder(
                    padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 32),
                    itemCount: provider.notifications.length,
                    itemBuilder: (context, index) {
                      final notif = provider.notifications[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Dismissible(
                          key: Key(notif.id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) =>
                              provider.removeNotification(notif.id),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.delete_rounded,
                              color: _kWhite,
                              size: 20,
                            ),
                          ),
                          child: GestureDetector(
                            onTap: () {
                              if (!notif.isRead) {
                                provider.markAsRead(notif.id);
                              }
                            },
                            child: _NotificationCard(
                              notification: notif,
                              isSmall: isSmall,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Notification Card ─────────────────────────────────────────────────────────

class _NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final bool isSmall;

  const _NotificationCard({
    required this.notification,
    required this.isSmall,
  });

  IconData get _icon {
    switch (notification.type) {
      case 'overtime':
        return Icons.warning_amber_rounded;
      case 'shift_complete':
        return Icons.check_circle_outline_rounded;
      case 'missed_checkout':
        return Icons.access_alarm_rounded;
      case 'sync':
        return Icons.sync_rounded;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color get _accentColor {
    switch (notification.type) {
      case 'overtime':
        return const Color(0xFFF59E0B);
      case 'shift_complete':
        return const Color(0xFF10B981);
      case 'missed_checkout':
        return const Color(0xFFEF4444);
      case 'sync':
        return const Color(0xFF3B82F6);
      default:
        return _kBlack;
    }
  }

  String get _relativeTime {
    final now = DateTime.now();
    final diff = now.difference(notification.timestamp);

    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${notification.timestamp.day}/${notification.timestamp.month}';
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: EdgeInsets.all(isSmall ? 14 : 18),
          decoration: BoxDecoration(
            color: notification.isRead
                ? _kWhite.withValues(alpha: 0.5)
                : _kWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: notification.isRead
                  ? _kBlack.withValues(alpha: 0.15)
                  : _kBlack,
              width: notification.isRead ? 1 : 1.5,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _accentColor.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: Icon(_icon, color: _accentColor, size: 18),
              ),
              const SizedBox(width: 14),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: isSmall ? 13 : 14,
                              fontWeight: notification.isRead
                                  ? FontWeight.w700
                                  : FontWeight.w900,
                              color: notification.isRead ? _kMuted : _kBlack,
                            ),
                          ),
                        ),
                        if (!notification.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _accentColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      style: TextStyle(
                        fontSize: isSmall ? 11 : 12,
                        color: _kMuted,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _relativeTime,
                      style: TextStyle(
                        fontSize: 10,
                        color: _kMuted.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Empty State ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final bool isSmall;
  const _EmptyState({required this.isSmall});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              border: Border.all(color: _kBlack.withValues(alpha: 0.15), width: 1.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.notifications_off_outlined,
              size: isSmall ? 36 : 44,
              color: _kMuted.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'ALL CLEAR',
            style: TextStyle(
              fontSize: isSmall ? 14 : 16,
              fontWeight: FontWeight.w900,
              color: _kBlack,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No notifications yet.\nThey\'ll show up here as you use the app.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isSmall ? 12 : 13,
              color: _kMuted,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
