import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartmoked/models/session.dart';
import 'package:smartmoked/navigation.dart';
import 'package:smartmoked/screens/my_reports_screen.dart';
import 'package:smartmoked/services/api_service.dart';
import 'package:smartmoked/utils/text_limit.dart';

const streetlight = 'The streetlight next to building 12 has been out for three days';

// Every request body the fake server received, in order.
List<Map<String, dynamic>> sent = [];

// A fake server: the My Reports list is empty; each report sent is recorded
// and gets the answer for that try (the last answer repeats if there are more
// tries than answers).
MockClient fakeServer(List<http.Response Function()> answers) {
  return MockClient((request) async {
    if (request.method == 'GET') return http.Response('[]', 200);
    sent.add(jsonDecode(request.body) as Map<String, dynamic>);
    return answers[(sent.length - 1).clamp(0, answers.length - 1)]();
  });
}

http.Response created() => http.Response(jsonEncode({'ticket': 'SM-1001', 'status': 'In triage'}), 201);
http.Response noNetwork() => throw http.ClientException('Connection refused');

// Opens My Reports as a signed-in resident, then New Report.
Future<void> openNewReport(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    navigatorObservers: [routeObserver], // as in the real app
    home: const MyReportsScreen(session: Session(token: 't1', role: 'resident')),
  ));
  await tester.tap(find.text('New report'));
  await tester.pumpAndSettle();
}

Future<void> fillIn(WidgetTester tester, {String text = streetlight, String address = 'Herzl 12'}) async {
  await tester.enterText(find.widgetWithText(TextField, 'What is the problem?'), text);
  await tester.enterText(find.widgetWithText(TextField, 'Address'), address);
}

Future<void> tapSend(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Send');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

String descriptionText(WidgetTester tester) =>
    tester.widget<TextField>(find.widgetWithText(TextField, 'What is the problem?')).controller!.text;

void main() {
  setUp(() {
    sent = [];
    // A safe default, so no test depends on the fake the previous test left.
    ApiService.client = fakeServer([created]);
  });

  // AC-4.1: the emergency notice is on New Report, before anything is typed.
  testWidgets('new report shows the emergency notice', (WidgetTester tester) async {
    await openNewReport(tester);
    expect(
      find.text('Not for emergencies – if anyone is at risk, call emergency services'),
      findsOneWidget,
    );
    expect(find.text('Please do not write names or phone numbers'), findsOneWidget); // FR-F2.3
  });

  // AC-1.1, AC-F2.13, AC-F2.10: ticket, team, warning; Done returns to My Reports.
  testWidgets('valid report opens Confirmation', (WidgetTester tester) async {
    ApiService.client = fakeServer([created]);
    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester);

    expect(find.text('SM-1001'), findsOneWidget);
    expect(find.text('Sent to the triage team'), findsOneWidget);
    expect(find.text('If anyone is at risk, call emergency services now'), findsOneWidget);
    expect(sent.single['description'], streetlight);
    expect(sent.single['group'], 'Not sure');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
    expect(sent.length, 1); // not sent again
  });

  // AC-1.2: short text (spaces do not count) - nothing is sent.
  testWidgets('short description shows a message', (WidgetTester tester) async {
    ApiService.client = fakeServer([created]);
    await openNewReport(tester);
    await fillIn(tester, text: '   broken     ');
    await tapSend(tester);

    expect(find.text('Please describe the problem in at least 10 characters'), findsOneWidget);
    expect(sent, isEmpty);
  });

  // AC-1.4
  testWidgets('short address shows a message', (WidgetTester tester) async {
    ApiService.client = fakeServer([created]);
    await openNewReport(tester);
    await fillIn(tester, address: 'abc');
    await tapSend(tester);

    expect(find.text('Add an address of at least 5 characters'), findsOneWidget);
    expect(sent, isEmpty);
  });

  // AC-1.3, NFR-F2.7: typing stops at 1000 code points; an emoji outside the
  // basic range counts once (Dart's .length would count it twice).
  testWidgets('description stops at 1000 characters', (WidgetTester tester) async {
    await openNewReport(tester);
    await tester.enterText(find.widgetWithText(TextField, 'What is the problem?'), 'a' * 1200);
    await tester.pump();
    expect(descriptionText(tester).runes.length, 1000);
    expect(find.text('1000/1000'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'What is the problem?'), '${'a' * 999}👍');
    await tester.pump();
    expect(descriptionText(tester).endsWith('👍'), isTrue);
    expect(find.text('1000/1000'), findsOneWidget);
  });

  // AC-1.5: two quick taps send one report.
  testWidgets('double tap sends one report', (WidgetTester tester) async {
    ApiService.client = fakeServer([created]);
    await openNewReport(tester);
    await fillIn(tester);
    final button = find.widgetWithText(FilledButton, 'Send');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false); // same frame, before the rebuild
    await tester.pumpAndSettle();

    expect(sent.length, 1);
  });

  // AC-F2.6: no connection - the message, and everything typed stays.
  testWidgets('no connection keeps the text', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork]);
    await openNewReport(tester);
    await fillIn(tester);
    await tester.ensureVisible(find.text('Infrastructure'));
    await tester.tap(find.text('Infrastructure'));
    await tester.pumpAndSettle();
    await tapSend(tester);

    expect(find.text(ApiService.reportNotSent), findsOneWidget);
    expect(descriptionText(tester), streetlight);
    expect(find.text('Herzl 12'), findsOneWidget);
    expect(find.text('Infrastructure'), findsOneWidget);
    expect(sent.single['group'], 'Infrastructure');
  });

  // AC-F2.7: a retry of the unchanged report carries the same request id.
  testWidgets('retry uses the same request id', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork, created]);
    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester);
    await tapSend(tester);

    expect(sent.length, 2);
    expect(sent[1]['request_id'], sent[0]['request_id']);
    expect(find.text('SM-1001'), findsOneWidget);
  });

  // AC-F2.8: a report changed after a failure is a new report.
  testWidgets('a changed report gets a new request id', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork, created]);
    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester);
    await fillIn(tester, address: 'Herzl 14');
    await tapSend(tester);

    expect(sent[1]['request_id'], isNot(sent[0]['request_id']));
    expect(sent[1]['address'], 'Herzl 14');
  });

  // FR-13: typing a letter and deleting it, or re-picking the same group, is
  // still the same report - the retry keeps its request id.
  testWidgets('an edit that is undone keeps the request id', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork, created]);
    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester);
    await fillIn(tester, address: 'Herzl 12x');
    await fillIn(tester, address: 'Herzl 12');
    await tapSend(tester);

    expect(sent[1]['request_id'], sent[0]['request_id']);
  });

  // AC-F2.10: Back pressed while sending opens the question; when the answer
  // arrives, Confirmation replaces both, and Done returns to My Reports.
  testWidgets('back while sending still ends in My Reports', (WidgetTester tester) async {
    final answer = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      if (request.method == 'GET') return Future.value(http.Response('[]', 200));
      sent.add(jsonDecode(request.body) as Map<String, dynamic>);
      return answer.future;
    });
    await openNewReport(tester);
    await fillIn(tester);
    final button = find.widgetWithText(FilledButton, 'Send');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pageBack();
    // A fixed 1 s, not pumpAndSettle: the spinner never settles, and waiting
    // for it would run the clock past the 8 s timeout.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Discard this report?'), findsOneWidget);

    answer.complete(created());
    await tester.pumpAndSettle();
    expect(find.text('SM-1001'), findsOneWidget);
    expect(find.text('Discard this report?'), findsNothing);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
  });

  // Done on the Address keyboard only closes it: the group may still change.
  testWidgets('keyboard Done on Address does not send', (WidgetTester tester) async {
    ApiService.client = fakeServer([created]);
    await openNewReport(tester);
    await fillIn(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(sent, isEmpty);
  });

  // NFR-F2.7: a Hebrew report is written right to left.
  testWidgets('hebrew text is right to left', (WidgetTester tester) async {
    await openNewReport(tester);
    await fillIn(tester, text: 'הפנס ליד בניין 12 שבור!');
    await tester.pump();
    final field = tester.widget<TextField>(find.widgetWithText(TextField, 'What is the problem?'));
    expect(field.textDirection, TextDirection.rtl);
  });

  // AC-1.3: at the limit, a word typed in the middle is refused - the end of
  // the report is never cut instead.
  test('a full field refuses text inserted in the middle', () {
    final limit = CodePointLimit(10);
    const old = TextEditingValue(text: 'abcdefghij', selection: TextSelection.collapsed(offset: 5));
    const typed = TextEditingValue(text: 'abcdeXYZfghij', selection: TextSelection.collapsed(offset: 8));
    expect(limit.formatEditUpdate(old, typed).text, 'abcdefghij');

    // With room for 2, only the first 2 inserted characters are kept.
    final roomy = CodePointLimit(12);
    expect(roomy.formatEditUpdate(old, typed).text, 'abcdeXYfghij');
  });

  // A keyboard suggestion replacing a word in a full field ("teh" -> "the ")
  // must not cut the end of the report.
  test('a replaced word in a full field keeps the end', () {
    final limit = CodePointLimit(20);
    const old = TextEditingValue(text: 'teh cat sat on matt!', selection: TextSelection.collapsed(offset: 3));
    const fixed = TextEditingValue(text: 'the  cat sat on matt!', selection: TextSelection.collapsed(offset: 4));
    final result = limit.formatEditUpdate(old, fixed).text;
    expect(result, endsWith('matt!'));
    expect(result.runes.length, 20);
  });

  // An emoji at the limit is never split in half.
  test('the limit never splits an emoji', () {
    final limit = CodePointLimit(5);
    const old = TextEditingValue(text: 'abcd', selection: TextSelection.collapsed(offset: 4));
    const typed = TextEditingValue(text: 'abcd😀😀', selection: TextSelection.collapsed(offset: 8));
    expect(limit.formatEditUpdate(old, typed).text, 'abcd😀');
  });

  // Discard chosen while the report is already on its way: if it is not
  // saved, the screen closes as asked; nothing is sent later.
  testWidgets('discard while sending, then not sent: closes', (WidgetTester tester) async {
    final answer = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      if (request.method == 'GET') return Future.value(http.Response('[]', 200));
      sent.add(jsonDecode(request.body) as Map<String, dynamic>);
      return answer.future;
    });
    await openNewReport(tester);
    await fillIn(tester);
    final button = find.widgetWithText(FilledButton, 'Send');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Discard'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('New Report'), findsOneWidget); // waits for the answer
    // Back again while waiting: no second question.
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Discard this report?'), findsNothing);

    answer.completeError(http.ClientException('Connection refused'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
    expect(find.text('New Report'), findsNothing);
    expect(sent, hasLength(1));
  });

  // ... and if it was saved, the resident is told so: Confirmation.
  testWidgets('discard while sending, then saved: Confirmation', (WidgetTester tester) async {
    final answer = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      if (request.method == 'GET') return Future.value(http.Response('[]', 200));
      sent.add(jsonDecode(request.body) as Map<String, dynamic>);
      return answer.future;
    });
    await openNewReport(tester);
    await fillIn(tester);
    final button = find.widgetWithText(FilledButton, 'Send');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Discard'));
    await tester.pump(const Duration(seconds: 1));

    answer.complete(created());
    await tester.pumpAndSettle();
    expect(find.text('SM-1001'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
  });

  // AC-F2.9: 401 -> Sign in with the message, and no screen left behind it.
  testWidgets('expired sign-in opens Sign in', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => http.Response('{"detail":"Please sign in again"}', 401)]);
    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester);

    expect(find.text(ApiService.signInExpired), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  // AC-F2.11: Back with text asks first; Keep writing keeps it, Discard leaves.
  testWidgets('back with text asks to discard', (WidgetTester tester) async {
    await openNewReport(tester);
    await fillIn(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard this report?'), findsOneWidget);
    await tester.tap(find.text('Keep writing'));
    await tester.pumpAndSettle();
    expect(descriptionText(tester), streetlight);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
  });

  // An empty form leaves at once, without the question.
  testWidgets('back with an empty form leaves at once', (WidgetTester tester) async {
    await openNewReport(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard this report?'), findsNothing);
    expect(find.text('My Reports'), findsOneWidget);
  });

  // NFR-F2.6: at the largest text size the privacy hint is shown whole.
  testWidgets('privacy hint is not cut at large text', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915); // a common phone, in dp
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await openNewReport(tester);
    final hint = tester.renderObject<RenderParagraph>(
        find.text('Please do not write names or phone numbers'));
    expect(hint.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull); // nothing overflows (the group field)

    // ...and Confirmation, after a real send at the same size.
    ApiService.client = fakeServer([created]);
    await fillIn(tester);
    await tapSend(tester);
    expect(find.text('SM-1001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Screen readers name both fields (their labels are their names).
  testWidgets('screen readers name the fields', (WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    await openNewReport(tester);
    expect(find.bySemanticsLabel(RegExp('What is the problem')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Address')), findsOneWidget);
    handle.dispose();
  });

  // NFR-F2.6: landscape with the keyboard open scrolls instead of overflowing.
  testWidgets('new report fits in landscape with the keyboard open', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 240); // the keyboard
    addTearDown(tester.view.reset);
    ApiService.client = fakeServer([noNetwork]);

    await openNewReport(tester);
    await fillIn(tester);
    await tapSend(tester); // the error line makes the form taller still

    expect(tester.takeException(), isNull);
    expect(sent.length, 1); // Send was reachable and really tapped
  });
}
