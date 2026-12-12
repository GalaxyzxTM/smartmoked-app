import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smartmoked/main.dart';

void main() {
  // Builds the whole app off-screen and checks it opens on Sign in.
  testWidgets('app starts on the Sign in screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartMokedApp());

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  // AC-13.4: an empty form shows a message and sends nothing to the server.
  testWidgets('empty fields show a message', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartMokedApp());

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump(); // rebuild after setState

    expect(find.text('Enter your email and password'), findsOneWidget);
  });
}
