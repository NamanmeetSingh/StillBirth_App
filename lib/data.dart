import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'rules.dart';
import 'sample_data.dart';

/// A save or load that failed for a reason worth showing the doctor.
class DataError implements Exception {
  const DataError(this.message);
  final String message;

  @override
  String toString() => message;
}

const _duplicateCode = DataError('That patient code is already used');

/// Where records live: Supabase for a signed-in doctor, memory for the demo.
abstract class Backend {
  Future<Records> load();
  Future<void> savePatients(List<Patient> patients);
  Future<void> saveVisits(List<Visit> visits);
  Future<void> saveAppointments(List<Appointment> appointments);

  /// Also deletes the patients' visits and appointments.
  Future<void> deletePatients(List<String> ids);
  Future<void> deleteVisit(String id);
  Future<void> deleteAppointment(String id);
}

class MemoryBackend implements Backend {
  MemoryBackend([Records seed = const Records()])
      : _patients = {for (final p in seed.patients) p.id: p},
        _visits = {for (final v in seed.visits) v.id: v},
        _appointments = {for (final a in seed.appointments) a.id: a};

  final Map<String, Patient> _patients;
  final Map<String, Visit> _visits;
  final Map<String, Appointment> _appointments;

  @override
  Future<Records> load() async => Records(
        patients: _patients.values.toList(),
        visits: _visits.values.toList(),
        appointments: _appointments.values.toList(),
      );

  @override
  Future<void> savePatients(List<Patient> patients) async {
    for (final p in patients) {
      if (_patients.values.any((o) => o.id != p.id && o.code == p.code)) {
        throw _duplicateCode;
      }
      _patients[p.id] = p;
    }
  }

  @override
  Future<void> saveVisits(List<Visit> visits) async =>
      _visits.addAll({for (final v in visits) v.id: v});

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async =>
      _appointments.addAll({for (final a in appointments) a.id: a});

  @override
  Future<void> deletePatients(List<String> ids) async {
    _patients.removeWhere((id, _) => ids.contains(id));
    _visits.removeWhere((_, v) => ids.contains(v.patientId));
    _appointments.removeWhere((_, a) => ids.contains(a.patientId));
  }

  @override
  Future<void> deleteVisit(String id) async => _visits.remove(id);

  @override
  Future<void> deleteAppointment(String id) async => _appointments.remove(id);
}

/// The database's row-level security limits every call to the signed-in doctor.
class SupabaseBackend implements Backend {
  SupabaseBackend(this.client);
  final SupabaseClient client;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw _duplicateCode;
      throw DataError('The server refused that: ${e.message}');
    } catch (e) {
      debugPrint('Supabase call failed: $e');
      throw const DataError(
          'Could not reach the server. Check your connection and try again.');
    }
  }

  // ponytail: loads everything, and the server caps a reply at 1000 rows.
  // Page through the tables when one doctor gets near that.
  @override
  Future<Records> load() => _run(() async {
        final results = await Future.wait([
          client.from('patients').select(),
          client.from('visits').select(),
          client.from('appointments').select(),
        ]);
        return Records(
          patients: results[0].map(Patient.fromJson).toList(),
          visits: results[1].map(Visit.fromJson).toList(),
          appointments: results[2].map(Appointment.fromJson).toList(),
        );
      });

  Future<void> _upsert(String table, List<Map<String, dynamic>> rows) => _run(() async {
        if (rows.isNotEmpty) await client.from(table).upsert(rows);
      });

  @override
  Future<void> savePatients(List<Patient> patients) =>
      _upsert('patients', [for (final p in patients) p.toJson()]);

  @override
  Future<void> saveVisits(List<Visit> visits) =>
      _upsert('visits', [for (final v in visits) v.toJson()]);

  @override
  Future<void> saveAppointments(List<Appointment> appointments) =>
      _upsert('appointments', [for (final a in appointments) a.toJson()]);

  @override
  Future<void> deletePatients(List<String> ids) => _run(() async {
        if (ids.isNotEmpty) {
          await client.from('patients').delete().inFilter('id', ids);
        }
      });

  @override
  Future<void> deleteVisit(String id) =>
      _run(() => client.from('visits').delete().eq('id', id));

  @override
  Future<void> deleteAppointment(String id) =>
      _run(() => client.from('appointments').delete().eq('id', id));
}

/// Everything the screens show for one signed-in (or demo) doctor.
class AppState extends ChangeNotifier {
  AppState({
    required this.backend,
    required this.doctorName,
    required this.signOut,
    this.specialty = '',
    this.email,
    this.userId,
  });

  final Backend backend;
  final String doctorName;
  final String specialty;
  final String? email;
  final String? userId;
  final VoidCallback signOut;

  bool get isDemo => userId == null;

  List<Patient> patients = [];
  List<Visit> visits = [];
  List<Appointment> appointments = [];
  bool loaded = false;
  String? loadError;
  bool _disposed = false;

  Future<void> reload() async {
    try {
      final records = await backend.load();
      patients = [...records.patients]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      visits = [...records.visits]
        ..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
        });
      appointments = [...records.appointments]
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
      loaded = true;
      loadError = null;
    } on DataError catch (e) {
      loadError = e.message;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Patient? patient(String id) => patients.where((p) => p.id == id).firstOrNull;

  /// Newest first.
  List<Visit> visitsFor(String patientId) =>
      visits.where((v) => v.patientId == patientId).toList();

  List<Appointment> appointmentsFor(String patientId) =>
      appointments.where((a) => a.patientId == patientId).toList();

  Assessment assessmentFor(Patient p) =>
      assess(p, visitsFor(p.id), today: DateTime.now());

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } finally {
      await reload();
    }
  }

  Future<void> savePatient(Patient p) => _change(() => backend.savePatients([p]));
  Future<void> saveVisit(Visit v) => _change(() => backend.saveVisits([v]));
  Future<void> saveAppointment(Appointment a) =>
      _change(() => backend.saveAppointments([a]));
  Future<void> deletePatient(String id) =>
      _change(() => backend.deletePatients([id]));
  Future<void> deleteVisit(String id) => _change(() => backend.deleteVisit(id));
  Future<void> deleteAppointment(String id) =>
      _change(() => backend.deleteAppointment(id));

  bool get hasSampleData =>
      patients.any((p) => p.code.startsWith(sampleCodePrefix));

  Future<void> loadSampleData() => _change(() async {
        final sample = sampleData(DateTime.now());
        await backend.savePatients(sample.patients);
        await backend.saveVisits(sample.visits);
        await backend.saveAppointments(sample.appointments);
      });

  Future<void> removeSampleData() => _change(() => backend.deletePatients([
        for (final p in patients)
          if (p.code.startsWith(sampleCodePrefix)) p.id,
      ]));
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
