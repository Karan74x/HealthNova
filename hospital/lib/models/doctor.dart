/// A doctor's working days and hours, read by the backend from their free-text
/// availability so that the app and the booking check always agree.
class DoctorSchedule {
  const DoctorSchedule({
    required this.weekdays,
    required this.startMinutes,
    required this.endMinutes,
  });

  /// Half-hour visits; the last one ends at closing time, as the backend expects.
  static const int slotMinutes = 30;

  /// Values of [DateTime.weekday], so Monday is 1.
  final Set<int> weekdays;

  /// Minutes from midnight.
  final int startMinutes;
  final int endMinutes;

  /// Null when the backend could not read the hours, or sent nothing usable.
  static DoctorSchedule? fromJson(Object? json) {
    if (json is! Map) return null;
    final days = json['weekdays'];
    final start = json['startMinutes'];
    final end = json['endMinutes'];
    if (days is! List || start is! int || end is! int) return null;
    final weekdays = days.whereType<int>().where((d) => d >= 1 && d <= 7).toSet();
    if (weekdays.isEmpty || end - start < slotMinutes) return null;
    return DoctorSchedule(weekdays: weekdays, startMinutes: start, endMinutes: end);
  }

  bool worksOn(DateTime day) => weekdays.contains(day.weekday);

  /// Bookable times, written the way appointments store them: "04:30 PM".
  List<String> get slots => [
        for (var minutes = startMinutes;
            minutes + slotMinutes <= endMinutes;
            minutes += slotMinutes)
          _label(minutes),
      ];

  static String _label(int minutes) {
    final hour = minutes ~/ 60;
    final twelveHour = hour % 12 == 0 ? 12 : hour % 12;
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '${twelveHour.toString().padLeft(2, '0')}:$minute ${hour < 12 ? 'AM' : 'PM'}';
  }
}

/// A doctor as the patient app sees them: the public profile plus the name
/// from the doctor's account.
class Doctor {
  const Doctor({
    required this.id,
    required this.name,
    required this.email,
    required this.specialization,
    required this.qualification,
    required this.experience,
    required this.hospital,
    required this.fee,
    required this.availability,
    this.schedule,
  });

  final String id;
  final String name;
  final String email;
  final String specialization;
  final String qualification;
  final int experience;
  final String hospital;
  final num fee;
  final String availability;
  final DoctorSchedule? schedule;

  factory Doctor.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};
    return Doctor(
      id: _text(json['_id']),
      name: _text(user['name']),
      email: _text(user['email']),
      specialization: _text(json['specialization']),
      qualification: _text(json['qualification']),
      experience: json['experience'] is num
          ? (json['experience'] as num).toInt()
          : 0,
      hospital: _text(json['hospital']),
      fee: json['fee'] is num ? json['fee'] as num : 0,
      availability: _text(json['availability']),
      schedule: DoctorSchedule.fromJson(json['schedule']),
    );
  }

  /// "Dr. Meera Shah"; names already starting with "Dr" are left alone.
  String get displayName {
    final base = name.isNotEmpty ? name : email;
    if (base.isEmpty) return 'Doctor';
    return base.toLowerCase().startsWith('dr') ? base : 'Dr. $base';
  }

  String get initials {
    final source = (name.isNotEmpty ? name : email)
        .replaceFirst(RegExp(r'^dr\.?\s*', caseSensitive: false), '')
        .trim();
    if (source.isEmpty) return 'DR';
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length > 1) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return source.substring(0, source.length > 1 ? 2 : 1).toUpperCase();
  }

  String get feeLabel => fee > 0 ? '₹${fee.round()}' : 'Fee not set';

  static String _text(Object? value) => value == null ? '' : value.toString().trim();
}
