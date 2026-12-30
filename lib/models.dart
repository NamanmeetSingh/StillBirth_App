// Plain Dart. The JSON keys are the database column names; doctor_id and
// created_at are filled in by the database.
import 'dart:math';

/// A random (version 4) UUID, so records have ids before they are saved.
String newId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [from] to [to], unaffected by clock changes.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

String _isoDate(DateTime d) => d.toIso8601String().substring(0, 10);

Set<String> _codes(Object? list) => {...(list as List? ?? const []).cast<String>()};

class Patient {
  Patient({
    required this.id,
    required this.code,
    required this.name,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.dueDate,
    this.previousBirths = 0,
    this.history = const {},
    this.deliveredOn,
  });

  final String id;
  final String code;
  final String name;
  final int age;
  final int heightCm;

  /// Weight before pregnancy or at booking, which BMI is based on.
  final double weightKg;
  final DateTime dueDate;
  final int previousBirths;
  final Set<String> history;
  final DateTime? deliveredOn;

  // Multiplied out so that an exact value such as 25.0 is not 24.999999999.
  double get bmi => weightKg * 10000 / (heightCm * heightCm);

  /// Days of pregnancy on [day]; 280 on the due date.
  int gestationalDays(DateTime day) => 280 - daysBetween(day, dueDate);

  Patient withDelivery(DateTime? day) => Patient(
        id: id,
        code: code,
        name: name,
        age: age,
        heightCm: heightCm,
        weightKg: weightKg,
        dueDate: dueDate,
        previousBirths: previousBirths,
        history: history,
        deliveredOn: day,
      );

  factory Patient.fromJson(Map<String, dynamic> json) => Patient(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        age: json['age'] as int,
        heightCm: json['height_cm'] as int,
        weightKg: (json['weight_kg'] as num).toDouble(),
        dueDate: DateTime.parse(json['due_date'] as String),
        previousBirths: json['previous_births'] as int,
        history: _codes(json['history']),
        deliveredOn: json['delivered_on'] == null
            ? null
            : DateTime.parse(json['delivered_on'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'age': age,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'due_date': _isoDate(dueDate),
        'previous_births': previousBirths,
        'history': history.toList(),
        'delivered_on': deliveredOn == null ? null : _isoDate(deliveredOn!),
      };
}

class Visit {
  Visit({
    required this.id,
    required this.patientId,
    required this.date,
    this.weightKg,
    this.systolic,
    this.diastolic,
    this.findings = const {},
    this.notes = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String patientId;
  final DateTime date;
  final double? weightKg;
  final int? systolic;
  final int? diastolic;

  /// Warning signs and things found at this visit.
  final Set<String> findings;
  final String notes;

  /// Orders two visits entered for the same day. The database sets its own.
  final DateTime createdAt;

  factory Visit.fromJson(Map<String, dynamic> json) => Visit(
        id: json['id'] as String,
        patientId: json['patient_id'] as String,
        date: DateTime.parse(json['visit_date'] as String),
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        systolic: json['systolic'] as int?,
        diastolic: json['diastolic'] as int?,
        findings: _codes(json['findings']),
        notes: json['notes'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'patient_id': patientId,
        'visit_date': _isoDate(date),
        'weight_kg': weightKg,
        'systolic': systolic,
        'diastolic': diastolic,
        'findings': findings.toList(),
        'notes': notes,
      };
}

class Appointment {
  Appointment({
    required this.id,
    required this.patientId,
    required this.startsAt,
    required this.purpose,
    this.done = false,
  });

  final String id;
  final String patientId;
  final DateTime startsAt;
  final String purpose;
  final bool done;

  Appointment withDone(bool value) => Appointment(
        id: id,
        patientId: patientId,
        startsAt: startsAt,
        purpose: purpose,
        done: value,
      );

  factory Appointment.fromJson(Map<String, dynamic> json) => Appointment(
        id: json['id'] as String,
        patientId: json['patient_id'] as String,
        startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
        purpose: json['purpose'] as String,
        done: json['done'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'patient_id': patientId,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'purpose': purpose,
        'done': done,
      };
}
