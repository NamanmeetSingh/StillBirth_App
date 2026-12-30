import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:my_flutter_app/models.dart';
import 'package:my_flutter_app/rules.dart';
import 'package:my_flutter_app/sample_data.dart';

final today = DateTime(2026, 6, 15);

/// 30 weeks pregnant today, with nothing that counts as a risk factor.
Patient patient({
  int age = 28,
  double weight = 55,
  int births = 1,
  int weeks = 30,
  Set<String> history = const {},
  DateTime? delivered,
}) =>
    Patient(
      id: newId(),
      code: 'T-1',
      name: 'Test Person',
      age: age,
      heightCm: 160,
      weightKg: weight,
      dueDate: today.add(Duration(days: 280 - weeks * 7)),
      previousBirths: births,
      history: history,
      deliveredOn: delivered,
    );

Visit visit({int? systolic, int? diastolic, Set<String> findings = const {}}) =>
    Visit(
      id: newId(),
      patientId: 'p',
      date: today,
      weightKg: 60,
      systolic: systolic,
      diastolic: diastolic,
      findings: findings,
    );

Assessment check(Patient p, [Visit? v]) =>
    assess(p, [if (v != null) v], today: today);

void main() {
  test('nothing recorded means no listed factors', () {
    expect(check(patient()).level, Level.clear);
  });

  test('every warning sign means assess now', () {
    for (final sign in warningLabels.keys) {
      expect(check(patient(), visit(findings: {sign})).level, Level.urgent,
          reason: sign);
    }
  });

  test('blood pressure: 160/110 is urgent, 140/90 is a risk factor', () {
    for (final (systolic, diastolic) in [(160, 80), (130, 110)]) {
      final result =
          check(patient(), visit(systolic: systolic, diastolic: diastolic));
      expect(result.level, Level.urgent);
      expect(result.factors, isEmpty);
    }
    expect(check(patient(), visit(systolic: 140, diastolic: 80)).factors,
        ['Raised blood pressure']);
    expect(check(patient(), visit(systolic: 139, diastolic: 89)).level,
        Level.clear);
  });

  test('a high reading stands until a newer one replaces it', () {
    final high = visit(systolic: 170, diastolic: 115);
    Assessment after(Visit newer) =>
        assess(patient(), [newer, high], today: today);

    expect(after(visit()).level, Level.urgent);
    expect(after(visit(systolic: 118, diastolic: 76)).level, Level.clear);
  });

  test('history, age, weight, first baby and overdue are listed', () {
    expect(
        check(patient(
          age: 35,
          weight: 64, // BMI 25.0
          births: 0,
          weeks: 41,
          history: {'tobacco', 'previous_caesarean'},
        )).factors,
        [
          'Uses tobacco',
          'Age 35 or over',
          'BMI 25 or more',
          'No previous birth',
          '41 weeks or more',
        ]);
  });

  test('a delivered pregnancy raises nothing', () {
    final result = check(patient(delivered: today),
        visit(findings: {'bleeding'}));
    expect(result.level, Level.delivered);
    expect(result.urgent, isEmpty);
  });

  test('gestation is counted in calendar days back from the due date', () {
    expect(patient(weeks: 30).gestationalDays(today), 210);
    expect(patient(weeks: 30).gestationalDays(today.add(const Duration(days: 200))),
        410);
  });

  test('records survive a trip through their database form', () {
    final sample = sampleData(today);
    for (final p in sample.patients) {
      expect(Patient.fromJson(p.toJson()).toJson(), p.toJson());
    }
    for (final v in sample.visits) {
      expect(Visit.fromJson(v.toJson()).toJson(), v.toJson());
    }
    for (final a in sample.appointments) {
      expect(Appointment.fromJson(a.toJson()).toJson(), a.toJson());
    }
  });

  test('sample data is marked as such and shows every kind of patient', () {
    final sample = sampleData(today);
    final codes = [for (final p in sample.patients) p.code];
    expect(codes.toSet(), hasLength(codes.length));
    expect(codes.every((c) => c.startsWith(sampleCodePrefix)), isTrue);

    final levels = {
      for (final p in sample.patients)
        assess(
                p,
                sample.visits.where((v) => v.patientId == p.id).toList()
                  ..sort((a, b) => b.date.compareTo(a.date)),
                today: today)
            .level,
    };
    expect(levels, Level.values.toSet());
  });

  test('the app and the database agree on columns and allowed values', () {
    final sql = File('supabase/migrations/20261230000000_init.sql')
        .readAsStringSync();
    final sample = sampleData(today);
    final keys = {
      ...sample.patients.first.toJson().keys,
      ...sample.visits.first.toJson().keys,
      ...sample.appointments.first.toJson().keys,
    };
    for (final key in keys) {
      expect(sql, matches(RegExp('^  $key ', multiLine: true)), reason: key);
    }
    for (final code in [
      ...historyLabels.keys,
      ...warningLabels.keys,
      ...findingLabels.keys,
    ]) {
      expect(sql, contains("'$code'"), reason: code);
    }
  });

  test('ids are version 4 UUIDs', () {
    expect(
        newId(),
        matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
  });
}
