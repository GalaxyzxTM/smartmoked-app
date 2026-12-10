import 'package:flutter_test/flutter_test.dart';

import 'package:smartmoked/main.dart';

void main() {
  // Builds the whole app off-screen and checks the first screen appears.
  testWidgets('app starts on the SmartMoked home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartMokedApp());

    expect(find.text('SmartMoked'), findsOneWidget);
    expect(find.text('A smart complaint hotline'), findsOneWidget);
  });
}
