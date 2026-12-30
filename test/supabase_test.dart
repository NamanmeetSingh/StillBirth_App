// The signed-in path, run against a stand-in for the Supabase server.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:my_flutter_app/data.dart';
import 'package:my_flutter_app/main.dart';
import 'package:my_flutter_app/models.dart';
import 'package:my_flutter_app/sample_data.dart';
import 'package:my_flutter_app/theme.dart';

const _user = {
  'id': '00000000-0000-4000-8000-000000000001',
  'aud': 'authenticated',
  'role': 'authenticated',
  'email': 'doctor@example.com',
  'app_metadata': <String, dynamic>{},
  'user_metadata': {'full_name': 'Dr. Test', 'specialty': 'Obstetrics'},
  'created_at': '2026-01-01T00:00:00Z',
};

String _token() {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.'
      '${part({'sub': _user['id'], 'exp': 4102444800})}.sig';
}

class FakeServer {
  final calls = <String>[];
  final bodies = <String, Object?>{};
  Map<String, List<Object?>> tables = {
    'patients': [],
    'visits': [],
    'appointments': [],
  };
  Map<String, Object?>? failWrites;

  SupabaseClient client() => SupabaseClient(
        'https://fake.supabase.test',
        'publishable-test-key',
        httpClient: MockClient(_handle),
        authOptions: const AuthClientOptions(
            autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
      );

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    calls.add('${request.method} $path ${request.url.query}'.trim());
    if (request.body.isNotEmpty) {
      bodies['${request.method} $path'] = jsonDecode(request.body);
    }
    http.Response json(Object? body, [int status = 200]) =>
        http.Response(jsonEncode(body), status,
            headers: {'content-type': 'application/json'}, request: request);

    if (path.endsWith('/signup')) return json(_user);
    if (path.endsWith('/token')) {
      return json({
        'access_token': _token(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'refresh',
        'user': _user,
      });
    }
    if (path.endsWith('/logout')) return json(null, 204);

    if (request.method == 'GET') return json(tables[path.split('/').last]);
    if (failWrites != null) return json(failWrites, 409);
    return json([], 201);
  }
}

void main() {
  test('loads the three tables into records', () async {
    final sample = sampleData(DateTime.now());
    final server = FakeServer()
      ..tables = {
        'patients': [for (final p in sample.patients) p.toJson()],
        'visits': [for (final v in sample.visits) v.toJson()],
        'appointments': [for (final a in sample.appointments) a.toJson()],
      };

    final records = await SupabaseBackend(server.client()).load();

    expect(records.patients, hasLength(sample.patients.length));
    expect(records.visits, hasLength(sample.visits.length));
    expect(records.appointments, hasLength(sample.appointments.length));
  });

  test('saves rows without a doctor id, which the database fills in', () async {
    final server = FakeServer();
    final patient = sampleData(DateTime.now()).patients.first;

    await SupabaseBackend(server.client()).savePatients([patient]);

    final rows = server.bodies['POST /rest/v1/patients'] as List;
    expect(rows.single, patient.toJson());
    expect((rows.single as Map).containsKey('doctor_id'), isFalse);
  });

  test('a used patient code is reported in plain words', () async {
    final server = FakeServer()
      ..failWrites = {'code': '23505', 'message': 'duplicate key'};

    expect(
      () => SupabaseBackend(server.client())
          .savePatients([sampleData(DateTime.now()).patients.first]),
      throwsA(isA<DataError>().having(
          (e) => e.message, 'message', 'That patient code is already used')),
    );
  });

  test('deletes by id', () async {
    final server = FakeServer();
    final id = newId();

    await SupabaseBackend(server.client()).deleteVisit(id);

    expect(server.calls.single, 'DELETE /rest/v1/visits id=eq.$id');
  });

  testWidgets('sign in, see your own patients, sign out', (tester) async {
    final sample = sampleData(DateTime.now());
    final server = FakeServer()
      ..tables['patients'] = [for (final p in sample.patients) p.toJson()];

    // The client decodes replies off the test's fake clock, so wait for real.
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsWidgets);
    }

    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        AntenatalApp(theme: ThemeController(), client: server.client()));

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const Key('email')), 'doctor@example.com');
    await tester.enterText(find.byKey(const Key('password')), 'long-enough');
    await tester.tap(find.byKey(const Key('submit')));
    await waitFor(find.text('Dr. Test'));
    await waitFor(find.text('Needs attention'));
    expect(find.text('Demo with made-up patients'), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await waitFor(find.text('Create account'));
  });
}
