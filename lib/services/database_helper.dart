import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/attendance_record.dart';

/// Data-access layer — all persistence is now backed by Supabase.
/// Row Level Security in Supabase ensures every query is automatically
/// scoped to the currently authenticated user; we add `user_id` filters
/// as a defence-in-depth measure.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  DatabaseHelper._();

  static SupabaseClient get _client => Supabase.instance.client;
  static String get _uid {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('User is not authenticated');
    return user.id;
  }

  static const _records = 'attendance_records';
  static const _settings = 'user_settings';

  // ── Attendance Records ────────────────────────────────────────────────────

  Future<AttendanceRecord> insertRecord(AttendanceRecord record) async {
    final row = await _client
        .from(_records)
        .insert({
          'user_id': _uid,
          'date': record.date,
          'office_in_time': record.officeInTime,
          'office_out_time': record.officeOutTime,
          'total_hours': record.totalHours,
        })
        .select()
        .single();
    return AttendanceRecord.fromMap(row);
  }

  Future<void> updateRecord(AttendanceRecord record) async {
    await _client
        .from(_records)
        .update({
          'office_in_time': record.officeInTime,
          'office_out_time': record.officeOutTime,
          'total_hours': record.totalHours,
        })
        .eq('id', record.id!)
        .eq('user_id', _uid);
  }

  /// Returns the most recent open (no out-time) record for [date], or the
  /// latest record for that date if all sessions are closed.
  Future<AttendanceRecord?> getRecordByDate(String date) async {
    final open = await _client
        .from(_records)
        .select()
        .eq('user_id', _uid)
        .eq('date', date)
        .filter('office_out_time', 'is', null)
        .order('id', ascending: false)
        .limit(1);

    if (open.isNotEmpty) {
      return AttendanceRecord.fromMap(open.first);
    }
    return null;
  }

  Future<List<AttendanceRecord>> getAllRecords() async {
    final rows = await _client
        .from(_records)
        .select()
        .eq('user_id', _uid)
        .order('date', ascending: false)
        .order('id', ascending: false);
    return (rows as List)
        .map((json) => AttendanceRecord.fromMap(json as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteRecord(int id) async {
    await _client.from(_records).delete().eq('id', id).eq('user_id', _uid);
  }

  // ── User Settings ─────────────────────────────────────────────────────────

  Future<double> getWorkDuration() async {
    final row = await _client
        .from(_settings)
        .select('work_duration_hours')
        .eq('user_id', _uid)
        .maybeSingle();
    return (row?['work_duration_hours'] as num?)?.toDouble() ?? 9.0;
  }

  Future<void> saveWorkDuration(double hours) async {
    await _client.from(_settings).upsert({
      'user_id': _uid,
      'work_duration_hours': hours,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
}
