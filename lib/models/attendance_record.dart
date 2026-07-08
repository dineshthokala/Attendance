class AttendanceRecord {
  final int? id;
  final String date;
  final String officeInTime;
  final String? officeOutTime;
  final double? totalHours;

  AttendanceRecord({
    this.id,
    required this.date,
    required this.officeInTime,
    this.officeOutTime,
    this.totalHours,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date,
      'office_in_time': officeInTime,
      'office_out_time': officeOutTime,
      'total_hours': totalHours,
    };
  }

  factory AttendanceRecord.fromMap(Map<String, dynamic> map) {
    return AttendanceRecord(
      id: map['id'] as int?,
      date: map['date'] as String,
      officeInTime: map['office_in_time'] as String,
      officeOutTime: map['office_out_time'] as String?,
      // SQLite may return whole-number REALs as int — handle both safely.
      totalHours: map['total_hours'] == null
          ? null
          : (map['total_hours'] as num).toDouble(),
    );
  }

  AttendanceRecord copyWith({
    int? id,
    String? date,
    String? officeInTime,
    String? officeOutTime,
    double? totalHours,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      date: date ?? this.date,
      officeInTime: officeInTime ?? this.officeInTime,
      officeOutTime: officeOutTime ?? this.officeOutTime,
      totalHours: totalHours ?? this.totalHours,
    );
  }
}
