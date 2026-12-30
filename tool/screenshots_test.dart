// Redraws the README pictures from the demo data:
//   flutter test tool/screenshots_test.dart --update-goldens
// Kept out of test/ because exact pixels differ between machines.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_flutter_app/main.dart';
import 'package:my_flutter_app/theme.dart';

/// Tests draw boxes for text unless real fonts are loaded from the Flutter SDK.
Future<void> loadFonts() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(read('Roboto-Regular.ttf'))
        ..addFont(read('Roboto-Medium.ttf'))
        ..addFont(read('Roboto-Bold.ttf')))
      .load();
  await (FontLoader('MaterialIcons')
        ..addFont(read('MaterialIcons-Regular.otf')))
      .load();
}

void main() {
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('$mode screenshots', (tester) async {
      debugDisableShadows = false;
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.platformBrightnessTestValue =
          dark ? Brightness.dark : Brightness.light;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> save(String name) => expectLater(find.byType(MaterialApp),
          matchesGoldenFile('../docs/screenshots/$name-$mode.png'));

      await tester.pumpWidget(AntenatalApp(theme: ThemeController()));
      await tap(find.text('Try the demo with made-up patients'));
      await save('home');

      await tap(find.text('Patients'));
      await save('patients');

      await tap(find.text('Lakshmi Iyer'));
      await save('record');

      debugDisableShadows = true;
    });
  }
}
