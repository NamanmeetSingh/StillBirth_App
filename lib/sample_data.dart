// Entirely made-up patients. Dates are worked out from today so the demo never
// goes stale. Sample patient codes start with "DEMO-", which is how they are
// found again when the sample data is removed.
import 'models.dart';

const sampleCodePrefix = 'DEMO-';

class Records {
  const Records({
    this.patients = const [],
    this.visits = const [],
    this.appointments = const [],
  });

  final List<Patient> patients;
  final List<Visit> visits;
  final List<Appointment> appointments;
}

Records sampleData(DateTime now) {
  final today = dateOnly(now);
  DateTime day(int offset) => DateTime(today.year, today.month, today.day + offset);
  DateTime at(int offset, int hour, [int minute = 0]) =>
      DateTime(today.year, today.month, today.day + offset, hour, minute);

  final patients = <Patient>[];
  final visits = <Visit>[];
  final appointments = <Appointment>[];

  String add(
    String code,
    String name, {
    required int age,
    required int height,
    required double weight,
    required int weeks,
    int days = 0,
    int births = 0,
    Set<String> history = const {},
    DateTime? delivered,
  }) {
    final id = newId();
    patients.add(Patient(
      id: id,
      code: '$sampleCodePrefix$code',
      name: name,
      age: age,
      heightCm: height,
      weightKg: weight,
      dueDate: day(280 - (weeks * 7 + days)),
      previousBirths: births,
      history: history,
      deliveredOn: delivered,
    ));
    return id;
  }

  void visit(String patient, int daysAgo, double weight, int systolic,
      int diastolic,
      {Set<String> findings = const {}, String notes = ''}) {
    visits.add(Visit(
      id: newId(),
      patientId: patient,
      date: day(-daysAgo),
      weightKg: weight,
      systolic: systolic,
      diastolic: diastolic,
      findings: findings,
      notes: notes,
    ));
  }

  void book(String patient, DateTime when, String purpose, {bool done = false}) {
    appointments.add(Appointment(
      id: newId(),
      patientId: patient,
      startsAt: when,
      purpose: purpose,
      done: done,
    ));
  }

  final asha = add('101', 'Asha Verma',
      age: 29, height: 158, weight: 58, weeks: 32, days: 3, births: 1);
  visit(asha, 28, 64.0, 112, 72);
  visit(asha, 0, 66.2, 116, 76,
      findings: {'reduced_movements'},
      notes: 'Reports fewer movements since last night.');
  book(asha, at(2, 10), 'Follow-up scan');

  final priya = add('102', 'Priya Nair',
      age: 37, height: 162, weight: 74, weeks: 36, history: {'ivf'});
  visit(priya, 21, 80.1, 122, 80);
  visit(priya, 7, 81.0, 126, 82, notes: 'Comfortable. Discussed birth plan.');
  book(priya, at(0, 11, 30), 'Routine check');
  book(priya, at(-7, 11), 'Routine check', done: true);

  final fatima = add('103', 'Fatima Shaikh',
      age: 24, height: 155, weight: 52, weeks: 24, days: 2, births: 1);
  visit(fatima, 14, 57.3, 108, 68);
  book(fatima, at(12, 9, 30), 'Glucose test');

  final harpreet = add('104', 'Harpreet Kaur',
      age: 31,
      height: 165,
      weight: 63,
      weeks: 29,
      births: 1,
      history: {'previous_stillbirth'});
  visit(harpreet, 35, 66.8, 118, 76);
  visit(harpreet, 6, 68.4, 120, 78, notes: 'Anxious; extra visits agreed.');
  book(harpreet, at(1, 9), 'Growth scan');

  final lakshmi = add('105', 'Lakshmi Iyer',
      age: 33,
      height: 152,
      weight: 66,
      weeks: 34,
      days: 1,
      births: 1,
      history: {'diabetes', 'chronic_hypertension', 'previous_caesarean'});
  visit(lakshmi, 14, 72.5, 142, 92);
  visit(lakshmi, 1, 73.4, 164, 112,
      findings: {'headache_vision', 'preeclampsia'},
      notes: 'Severe headache since morning.');
  book(lakshmi, at(-1, 16), 'Blood pressure check');

  final neha = add('106', 'Neha Gupta',
      age: 27, height: 160, weight: 55, weeks: 14, days: 4);
  visit(neha, 10, 56.0, 110, 70);
  book(neha, at(18, 10, 30), 'Anomaly scan');

  final sunita = add('107', 'Sunita Yadav',
      age: 40,
      height: 150,
      weight: 54,
      weeks: 37,
      days: 5,
      births: 3,
      history: {'tobacco'});
  visit(sunita, 14, 60.2, 128, 84);
  visit(sunita, 3, 60.3, 134, 86,
      findings: {'small_baby'}, notes: 'Fundal height below expected.');
  book(sunita, at(0, 15), 'Doppler scan');

  final anjali = add('108', 'Anjali Das',
      age: 22, height: 157, weight: 50, weeks: 20, births: 1);
  visit(anjali, 5, 53.6, 104, 66);
  book(anjali, at(23, 12), 'Routine check');

  final rekha = add('109', 'Rekha Joshi',
      age: 30, height: 161, weight: 58, weeks: 41, days: 1, births: 1);
  visit(rekha, 4, 70.0, 124, 80);
  book(rekha, at(1, 14), 'Discuss induction');

  final meera = add('110', 'Meera Pillai',
      age: 26,
      height: 159,
      weight: 54,
      weeks: 40,
      days: 6,
      delivered: day(-9));
  visit(meera, 16, 66.0, 114, 74);
  book(meera, at(-16, 10), 'Routine check', done: true);

  return Records(
    patients: patients,
    visits: visits,
    appointments: appointments,
  );
}
