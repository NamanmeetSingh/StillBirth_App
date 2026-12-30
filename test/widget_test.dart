import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_flutter_app/main.dart';
import 'package:my_flutter_app/theme.dart';

// A small phone (360x640) with a status bar.
void usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 90);
  addTearDown(tester.view.reset);
}

void useWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> type(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.enterText(find.byKey(Key(key)), text);
  // Lets the field scroll itself into view now, not during the next step.
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester) =>
    tester.pumpWidget(AntenatalApp(theme: ThemeController()));

Future<void> openDemo(WidgetTester tester) async {
  await start(tester);
  await tap(tester, find.text('Try the demo with made-up patients'));
}

Future<void> goTo(WidgetTester tester, String destination) async {
  await tap(
      tester,
      find.descendant(
          of: find.byWidgetPredicate(
              (w) => w is NavigationBar || w is NavigationRail),
          matching: find.text(destination)));
}

Future<void> openPatient(WidgetTester tester, String name) async {
  await goTo(tester, 'Patients');
  await tester.enterText(find.byType(TextField).first, name);
  await tester.pumpAndSettle();
  await tap(tester, find.widgetWithText(Card, name));
}

Future<void> fillPatient(WidgetTester tester,
    {required String name, required String code}) async {
  await type(tester, 'Patient name', name);
  await type(tester, 'Patient code', code);
  await type(tester, 'Age (years)', '30');
  await type(tester, 'Height (cm)', '160');
  await type(tester, 'Booking weight (kg)', '60');
  await type(tester, 'Previous births', '1');
  await tap(tester, find.byKey(const Key('Due date')));
  await tap(tester, find.text('OK'));
  await tap(tester, find.byKey(const Key('save')));
}

void main() {
  testWidgets('Back on another tab returns to Home', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await goTo(tester, 'Patients');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Dr. Meera Menon'), findsOneWidget);
  });

  testWidgets('welcome screen is centred on a wide window', (tester) async {
    useWindow(tester);
    await start(tester);

    expect(tester.getCenter(find.text('Sign in')).dx, 700);
  });

  testWidgets('sign-up rejects a bad email and a short password',
      (tester) async {
    usePhone(tester);
    await start(tester);
    await tap(tester, find.text('Create account'));

    await type(tester, 'email', 'notanemail');
    await type(tester, 'password', '1');
    await tap(tester, find.byKey(const Key('submit')));
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Use at least 8 characters'), findsOneWidget);

    await type(tester, 'name', 'Test Doctor');
    await type(tester, 'email', 'test@example.com');
    await type(tester, 'password', 'long-enough');
    await tap(tester, find.byKey(const Key('submit')));
    // There is no server in tests, and the app says so.
    expect(find.textContaining('No server'), findsOneWidget);
  });

  testWidgets('a new patient with a warning sign is flagged', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    expect(find.text('Dr. Meera Menon'), findsOneWidget);

    await tap(tester, find.text('Add patient'));
    await fillPatient(tester, name: 'Test Person', code: 'T-1');

    await openPatient(tester, 'Test Person');
    expect(find.text('No listed factors'), findsOneWidget);

    await tap(tester, find.text('Add visit'));
    await tap(tester, find.text('Reduced or changed fetal movements'));
    await tap(tester, find.byKey(const Key('save')));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(tester, find.text('Understood'));

    expect(find.text('Assess now'), findsOneWidget);
    expect(find.text('•  Reduced or changed fetal movements'), findsOneWidget);
  });

  testWidgets('patient form refuses blanks, bad numbers and a used code',
      (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await tap(tester, find.text('Add patient'));

    await tap(tester, find.byKey(const Key('save')));
    expect(find.text("Enter the patient's name"), findsOneWidget);
    expect(find.text('Choose a date'), findsOneWidget);

    await type(tester, 'Age (years)', '5');
    await tap(tester, find.byKey(const Key('save')));
    expect(find.text('Enter 10 to 60'), findsOneWidget);

    await fillPatient(tester, name: 'Test Person', code: 'DEMO-101');
    expect(find.text('That patient code is already used'), findsOneWidget);
    expect(find.byKey(const Key('save')), findsOneWidget, reason: 'still open');
  });

  testWidgets('blood pressure needs both numbers', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await openPatient(tester, 'Fatima Shaikh');
    await tap(tester, find.text('Add visit'));

    await type(tester, 'Systolic BP', '120');
    await tap(tester, find.byKey(const Key('save')));
    expect(find.text('Enter both numbers'), findsOneWidget);
  });

  testWidgets('a diagnosis carries over to the next visit', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await openPatient(tester, 'Lakshmi Iyer');
    await tap(tester, find.text('Add visit'));
    await tap(tester, find.byKey(const Key('save')));

    // Warning signs are not repeated, but pre-eclampsia and the last blood
    // pressure reading still count.
    expect(find.text('•  Pre-eclampsia'), findsOneWidget);
    expect(find.text('•  Blood pressure 160/110 or higher'), findsOneWidget);
    expect(find.text('•  Severe headache or vision changes'), findsNothing);
  });

  testWidgets('deleting a patient takes them off the list', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await openPatient(tester, 'Asha Verma');

    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text('Delete patient'));
    await tap(tester, find.widgetWithText(FilledButton, 'Delete'));

    expect(find.widgetWithText(Card, 'Asha Verma'), findsNothing);
    expect(find.text('No patient matches'), findsOneWidget);
  });

  testWidgets('an appointment can be booked and ticked off', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await openPatient(tester, 'Anjali Das');
    await tap(tester, find.text('Schedule'));

    await type(tester, 'Purpose', 'Test booking');
    await tap(tester, find.byKey(const Key('save')));
    await tester.scrollUntilVisible(find.text('Test booking'), 200,
        scrollable: find.byType(Scrollable).last);

    final card = find.widgetWithText(Card, 'Test booking');
    await tap(
        tester, find.descendant(of: card, matching: find.byType(Checkbox)));
    expect(
        tester
            .widget<Checkbox>(
                find.descendant(of: card, matching: find.byType(Checkbox)))
            .value,
        isTrue);
  });

  testWidgets('sample data can be removed and loaded again', (tester) async {
    usePhone(tester);
    await openDemo(tester);
    await goTo(tester, 'Settings');
    await tap(tester, find.text('Remove sample patients'));
    await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
    await goTo(tester, 'Home');
    await tap(tester, find.text('Load sample data'));
    expect(find.text('Needs attention'), findsOneWidget);
  });

  testWidgets('the theme switches and is remembered', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    usePhone(tester);
    await tester.pumpWidget(AntenatalApp(theme: ThemeController(prefs)));

    await tap(tester, find.byTooltip('Switch to dark mode'));
    expect(Theme.of(tester.element(find.text('Sign in'))).brightness,
        Brightness.dark);
    expect(ThemeController(prefs).value, ThemeMode.dark);
  });

  testWidgets('a wide window gets a side rail', (tester) async {
    useWindow(tester);
    await openDemo(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  // An overflow anywhere on screen fails the test by itself.
  for (final dark in [false, true]) {
    testWidgets(
        'every screen fits a small phone with large text '
        '(${dark ? 'dark' : 'light'})', (tester) async {
      usePhone(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      tester.platformDispatcher.platformBrightnessTestValue =
          dark ? Brightness.dark : Brightness.light;
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      Future<void> scrollThrough() async {
        for (var i = 0; i < 8; i++) {
          await tester.drag(
              find.byType(SingleChildScrollView).first, const Offset(0, -400));
          await tester.pumpAndSettle();
        }
      }

      await start(tester);
      await scrollThrough();
      await tap(tester, find.text('Create account'));
      await scrollThrough();
      await tap(tester, find.byKey(const Key('submit')));
      await scrollThrough();

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Try the demo with made-up patients'));
      for (final destination in [
        'Home',
        'Patients',
        'Schedule',
        'Reports',
        'Settings'
      ]) {
        await goTo(tester, destination);
        await scrollThrough();
      }

      await openPatient(tester, 'Lakshmi Iyer');
      await scrollThrough();
      await tap(tester, find.text('Add visit'));
      await scrollThrough();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Edit patient'));
      await scrollThrough();
    });
  }
}
