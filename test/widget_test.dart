import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_flutter_app/main.dart';

// A small phone (360x780) with a status bar.
void usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 90);
  addTearDown(tester.view.reset);
}

Future<void> open(WidgetTester tester, String route) async {
  await tester.pumpWidget(const PregnancyApp());
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await tester.pumpAndSettle();
}

Future<void> submit(
    WidgetTester tester, List<String> values, String button) async {
  for (var i = 0; i < values.length; i++) {
    await tester.enterText(find.byType(TextFormField).at(i), values[i]);
  }
  await tester.tap(find.text(button));
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('welcome screen is centred on a wide window', (tester) async {
    tester.view.physicalSize = const Size(2400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const PregnancyApp());

    expect(tester.getCenter(find.text('Getting Started')).dx, 1200);
  });

  testWidgets('sign-up rejects a bad email and a short password',
      (tester) async {
    usePhone(tester);
    await open(tester, '/signup');

    await submit(tester, ['notanemail', '1'], 'Sign Up');
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Use at least 8 characters'), findsOneWidget);

    await submit(tester, ['test@example.com', 'long-enough'], 'Sign Up');
    expect(find.text('Patient List'), findsOneWidget);
  });

  testWidgets('details form rejects blanks and never claims to have saved',
      (tester) async {
    usePhone(tester);
    await open(tester, '/details');

    await submit(tester, ['  ', '  ', '  '], 'Submit');
    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Please enter your pregnancy details'), findsOneWidget);
    expect(find.text("Enter any diseases, or 'None'"), findsOneWidget);

    await submit(tester, ['Test Patient', '20 weeks', 'None'], 'Submit');
    expect(find.textContaining('Not saved'), findsOneWidget);
    expect(find.textContaining('successfully'), findsNothing);
  });

  // An overflow anywhere on screen fails the test by itself.
  testWidgets('dashboard fits a small phone with large text', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, '/home');

    final name = tester.getTopLeft(find.text('Dr. Namanmeet Singh'));
    expect(name.dy, greaterThanOrEqualTo(30), reason: 'below the status bar');
  });
}
