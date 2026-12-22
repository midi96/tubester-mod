// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tubester/ui/home_screen.dart';

void main() {
  testWidgets('home screen shows the not-affiliated disclaimer',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(
      find.textContaining('not affiliated with Hitster'),
      findsOneWidget,
    );
  });

  testWidgets('home screen fits a small phone without overflowing',
      (tester) async {
    tester.view.physicalSize = const Size(720, 1280); // 360x640 at 2x
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(tester.takeException(), isNull);
  });
}
