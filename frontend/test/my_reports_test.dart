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
import 'package:smartmoked/utils/format.dart';

const streetlight = 'The streetlight next to building 12 has been out for three days';

Map<String, dynamic> row(String ticket, String text, {String status = 'In triage'}) => {
      'ticket': ticket,
      'status': status,
      'description': text,
      'updated_at': '2026-12-12T13:59:00+00:00',
    };

Map<String, dynamic> details({String status = 'In triage', List<Map<String, dynamic>> notes = const []}) => {
      'ticket': 'SM-1001',
      'status': status,
      'description': streetlight,
      'address': 'Herzl 12',
      'group': 'Not sure',
      'category': null,
      'department': null,
      'created_at': '2026-12-12T13:59:00+00:00',
      'updated_at': '2026-12-12T13:59:00+00:00',
      'notes': notes,
    };

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

// How many list requests the fake server got.
int listCalls = 0;

// A fake server. `lists` are the answers to GET /complaints, one per call
// (the last one repeats); `detail` answers GET /complaints/<ticket>.
MockClient fakeServer(List<http.Response Function()> lists, {http.Response Function()? detail}) {
  return MockClient((request) async {
    if (request.url.path == '/complaints') {
      listCalls++;
      return lists[(listCalls - 1).clamp(0, lists.length - 1)]();
    }
    return (detail ?? () => json(details()))();
  });
}

http.Response noNetwork() => throw http.ClientException('Connection refused');

Future<void> openMyReports(WidgetTester tester) async {
  await tester.pumpWidget(MaterialApp(
    navigatorObservers: [routeObserver],
    home: const MyReportsScreen(session: Session(token: 't1', role: 'resident')),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => listCalls = 0);

  // AC-3.2: no reports - the empty text and the New report button.
  testWidgets('no reports shows the empty state', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([])]);
    await openMyReports(tester);

    expect(find.text('No reports yet'), findsOneWidget);
    expect(find.text('New report'), findsOneWidget);

    // Pull-down works on the empty state too.
    await tester.fling(find.text('No reports yet'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(listCalls, 2);
  });

  // AC-F3.3: rows in the server's order (newest first), with all four parts.
  testWidgets('list shows ticket status text and date', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([row('SM-1002', 'The drain on the corner is blocked'), row('SM-1001', streetlight)]),
    ]);
    await openMyReports(tester);

    final first = tester.getTopLeft(find.text('SM-1002')).dy;
    final second = tester.getTopLeft(find.text('SM-1001')).dy;
    expect(first, lessThan(second));
    expect(find.text('In triage'), findsNWidgets(2));
    expect(find.text(streetlight), findsOneWidget);
    final lastChange = 'Last change: ${formatTime(DateTime.parse('2026-12-12T13:59:00+00:00'))}';
    expect(find.text(lastChange), findsNWidgets(2));
  });

  // AC-3.1: status In progress in the list; the note in the details.
  testWidgets('list and details show In progress and the note', (WidgetTester tester) async {
    ApiService.client = fakeServer(
      [() => json([row('SM-1001', streetlight, status: 'In progress')])],
      detail: () => json(details(status: 'In progress', notes: [
        {'text': 'A crew is on the way', 'created_at': '2026-12-12T14:30:00+00:00'},
      ])),
    );
    await openMyReports(tester);
    expect(find.text('In progress'), findsOneWidget);

    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('A crew is on the way'), findsOneWidget);
    expect(find.text('No notes from staff yet'), findsNothing);
  });

  // Screen reader: a row is one button, and its tap action opens the details.
  testWidgets('screen reader can open a row', (WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    ApiService.client = fakeServer([() => json([row('SM-1001', streetlight)])]);
    await openMyReports(tester);

    final rowLabel = RegExp(r'^SM-1001, In triage');
    expect(tester.getSemantics(find.bySemanticsLabel(rowLabel)),
        isSemantics(isButton: true, hasTapAction: true));
    // A screen reader's double tap: the semantics tap action, not a touch.
    tester.semantics.tap(find.semantics.byLabel(rowLabel));
    await tester.pumpAndSettle();

    expect(find.text('What you wrote'), findsOneWidget);
    handle.dispose();
  });

  // AC-F3.5, AC-F3.6: details show every field; unset ones say so; Back.
  testWidgets('tapping a row opens the details', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([row('SM-1001', streetlight)])]);
    await openMyReports(tester);

    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    final time = formatTime(DateTime.parse('2026-12-12T13:59:00+00:00'));
    expect(find.text('SM-1001'), findsOneWidget); // the title
    expect(find.text('In triage'), findsOneWidget);
    expect(find.text(time), findsNWidgets(2)); // Sent and Last change
    expect(find.text(streetlight), findsOneWidget);
    expect(find.text('Herzl 12'), findsOneWidget);
    expect(find.text('Not sure'), findsOneWidget);
    expect(find.text('Not assigned yet'), findsNWidgets(2)); // category, department
    expect(find.text('No notes from staff yet'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
  });

  // AC-F3.4: back from a screen above (Done on Confirmation) reloads the list.
  testWidgets('list reloads after a new report', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([]),
      () => json([row('SM-1001', streetlight)]),
    ]);
    await openMyReports(tester);
    expect(find.text('No reports yet'), findsOneWidget);

    // Stand-in for New Report -> Confirmation -> Done: a screen above closes.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('Confirmation'))));
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();

    expect(find.text('SM-1001'), findsOneWidget);
  });

  // AC-F3.4 through the real screens: the first list load is still pending
  // when the resident opens New Report, sends, and taps Done on Confirmation.
  testWidgets('done on confirmation shows the new report', (WidgetTester tester) async {
    final firstList = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      if (request.method == 'POST') {
        return Future.value(json({'ticket': 'SM-1001', 'status': 'In triage'}, 201));
      }
      listCalls++;
      if (listCalls == 1) return firstList.future; // slow, from before the report
      return Future.value(json([row('SM-1001', streetlight)]));
    });
    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [routeObserver],
      home: const MyReportsScreen(session: Session(token: 't1', role: 'resident')),
    ));
    await tester.tap(find.text('New report'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'What is the problem?'), streetlight);
    await tester.enterText(find.widgetWithText(TextField, 'Address'), 'Herzl 12');
    final send = find.widgetWithText(FilledButton, 'Send');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('SM-1001'), findsOneWidget); // Confirmation

    await tester.tap(find.text('Done'));
    await tester.pump();
    firstList.complete(json([])); // the old answer arrives last-but-one
    await tester.pumpAndSettle();

    expect(find.text('My Reports'), findsOneWidget);
    expect(find.text('SM-1001'), findsOneWidget);
    expect(find.text('No reports yet'), findsNothing);
  });

  // Try again after a failed first load shows a spinner while it runs.
  testWidgets('try again shows a spinner', (WidgetTester tester) async {
    final second = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      listCalls++;
      if (listCalls == 1) throw http.ClientException('Connection refused');
      return second.future;
    });
    await openMyReports(tester);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(ApiService.cannotLoadReports), findsNothing);
    second.complete(json([]));
    await tester.pumpAndSettle();
    expect(find.text('No reports yet'), findsOneWidget);
  });

  // AC-F3.4: a reload asked for during a slow first load is not dropped.
  testWidgets('reload asked during a load runs after it', (WidgetTester tester) async {
    final firstAnswer = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      listCalls++;
      if (listCalls == 1) return firstAnswer.future; // slow, without the new report
      return Future.value(json([row('SM-1001', streetlight)]));
    });
    await tester.pumpWidget(MaterialApp(
      navigatorObservers: [routeObserver],
      home: const MyReportsScreen(session: Session(token: 't1', role: 'resident')),
    ));
    await tester.tap(find.byTooltip('Refresh')); // asked while the first load runs
    await tester.pump();
    expect(listCalls, 1);

    firstAnswer.complete(json([]));
    await tester.pumpAndSettle();
    expect(listCalls, 2);
    expect(find.text('SM-1001'), findsOneWidget);
  });

  // AC-F3.7: Refresh shows the new status; many taps make one more load only.
  testWidgets('refresh shows the new status', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([row('SM-1001', streetlight)]),
      () => json([row('SM-1001', streetlight, status: 'Routed')]),
    ]);
    await openMyReports(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Routed'), findsOneWidget);
  });

  testWidgets('refresh many taps makes one request', (WidgetTester tester) async {
    final answer = Completer<http.Response>();
    ApiService.client = fakeServer([() => json([]), () => throw StateError('unused')]);
    await openMyReports(tester);
    ApiService.client = MockClient((request) {
      listCalls++;
      return answer.future;
    });
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Refresh'));
    }
    await tester.pump();
    expect(listCalls, 2); // the first load + one refresh running
    answer.complete(json([]));
    await tester.pumpAndSettle();
    expect(listCalls, 3); // + exactly one queued load
  });

  // AC-F3.8: first load fails - message and Try again, which works.
  testWidgets('list load failure shows Try again', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork, () => json([row('SM-1001', streetlight)])]);
    await openMyReports(tester);
    expect(find.text(ApiService.cannotLoadReports), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('SM-1001'), findsOneWidget);
  });

  testWidgets('server error shows Try again', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json({'detail': 'boom'}, 500)]);
    await openMyReports(tester);
    expect(find.text(ApiService.serverError), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  // FR-F3.3: a failed refresh keeps the list under a banner.
  testWidgets('failed refresh keeps the list under a banner', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([row('SM-1001', streetlight)]), noNetwork]);
    await openMyReports(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('SM-1001'), findsOneWidget);
    expect(find.textContaining('Could not refresh – showing your reports as of'), findsOneWidget);
  });

  // AC-F3.9: 401 on the list -> Sign in, nothing behind it.
  testWidgets('expired sign-in on the list opens Sign in', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json({'detail': 'Please sign in again'}, 401)]);
    await openMyReports(tester);
    expect(find.text(ApiService.signInExpired), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  testWidgets('expired sign-in on details opens Sign in', (WidgetTester tester) async {
    ApiService.client = fakeServer(
      [() => json([row('SM-1001', streetlight)])],
      detail: () => json({'detail': 'Please sign in again'}, 401),
    );
    await openMyReports(tester);
    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    expect(find.text(ApiService.signInExpired), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  // AC-F3.8 on details: message and Try again.
  testWidgets('details load failure shows Try again', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([row('SM-1001', streetlight)])], detail: noNetwork);
    await openMyReports(tester);
    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    expect(find.text(ApiService.cannotLoadReport), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  // AC-F3.10 in the app: not found offers Back only.
  testWidgets('not found shows Back only', (WidgetTester tester) async {
    ApiService.client = fakeServer(
      [() => json([row('SM-1001', streetlight)])],
      detail: () => json({'detail': 'Report not found'}, 404),
    );
    await openMyReports(tester);
    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    expect(find.text(ApiService.reportNotFound), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Back'));
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
  });

  // NFR-F3.6: a Hebrew report is shown right to left in the list.
  testWidgets('hebrew text in the list is right to left', (WidgetTester tester) async {
    const hebrew = 'הפנס ליד בניין 12 שבור!';
    ApiService.client = fakeServer([() => json([row('SM-1001', hebrew)])]);
    await openMyReports(tester);
    expect(tester.widget<Text>(find.text(hebrew)).textDirection, TextDirection.rtl);
  });

  // NFR-F3.5: landscape, many long rows - scrolls, no overflow.
  // NFR-F3.4: at the largest text on a small phone both screens fit: the
  // title is whole (shrunk, not cut), long labels do not break mid-word.
  testWidgets('both screens fit at the largest text size', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    ApiService.client = fakeServer([
      () => json([row('SM-1001', streetlight, status: 'In progress')])
    ], detail: () => json(details(status: 'In progress', notes: [
          {'text': 'A crew is on the way', 'created_at': '2026-12-12T14:30:00+00:00'}
        ])));

    await openMyReports(tester);
    final title = tester.renderObject<RenderParagraph>(find.text('My Reports'));
    expect(title.didExceedMaxLines, isFalse); // whole, not "My R..."
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('SM-1001'));
    await tester.pumpAndSettle();
    expect(find.text('Department'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Label above the value: "Department" gets the whole width (one line).
    final label = tester.getSize(find.text('Department'));
    final value = tester.getSize(find.text('Not assigned yet').last);
    expect(label.width, greaterThan(value.width / 2));
  });

  // Loading over a shown list: the thin bar's space is always there, so the
  // rows do not move when a refresh starts or ends.
  testWidgets('refresh bar does not move the list', (WidgetTester tester) async {
    final slow = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      listCalls++;
      if (listCalls == 1) return Future.value(json([row('SM-1001', streetlight)]));
      return slow.future;
    });
    await openMyReports(tester);
    final before = tester.getTopLeft(find.text('SM-1001'));

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.getTopLeft(find.text('SM-1001')), before);

    slow.complete(json([row('SM-1001', streetlight)]));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('SM-1001')), before);
  });

  // Scrolled down, then a failed refresh: the banner is still on screen.
  testWidgets('banner is seen when the list is scrolled down', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([for (var i = 30; i > 0; i--) row('SM-${1000 + i}', streetlight)]),
      noNetwork,
    ]);
    await openMyReports(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('SM-1030').hitTestable(), findsNothing); // really scrolled

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not refresh').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Try again').hitTestable(), findsOneWidget);
  });

  // An empty list and then a failed refresh: the banner and still the text.
  testWidgets('empty list with a failed refresh keeps the empty text', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([]), noNetwork]);
    await openMyReports(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not refresh'), findsOneWidget);
    expect(find.text('No reports yet'), findsOneWidget);
  });

  testWidgets('my reports fits in landscape', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    ApiService.client = fakeServer([
      () => json([for (var i = 30; i > 0; i--) row('SM-${1000 + i}', 'word ' * 40)]),
    ]);
    await openMyReports(tester);
    await tester.fling(find.byType(ListView), const Offset(0, -2000), 3000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
