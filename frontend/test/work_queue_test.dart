import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartmoked/models/session.dart';
import 'package:smartmoked/screens/work_queue_screen.dart';
import 'package:smartmoked/services/api_service.dart';
import 'package:smartmoked/utils/format.dart';

const streetlight = 'The streetlight next to building 12 has been out for three days';

Map<String, dynamic> item(String ticket, String text,
        {String status = 'In triage', String address = 'Herzl 12', String group = 'Not sure'}) =>
    {
      'ticket': ticket,
      'status': status,
      'description': text,
      'address': address,
      'group': group,
      'created_at': '2026-12-12T13:59:00+00:00',
    };

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

http.Response noNetwork() => throw http.ClientException('Connection refused');

// How many queue requests the fake server got.
int queueCalls = 0;

// A fake server: `answers` are the answers to GET /queue, one per call (the
// last one repeats).
MockClient fakeServer(List<http.Response Function()> answers) {
  return MockClient((request) async {
    expect(request.url.path, '/queue');
    expect(request.headers['Authorization'], 'Bearer t1');
    queueCalls++;
    return answers[(queueCalls - 1).clamp(0, answers.length - 1)]();
  });
}

Future<void> openQueue(WidgetTester tester, {String? department = 'Triage'}) async {
  await tester.pumpWidget(MaterialApp(
    home: WorkQueueScreen(session: Session(token: 't1', role: 'staff', department: department)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => queueCalls = 0);

  // AC-F4.1: the items in the server's order (oldest first), with their fields.
  testWidgets('queue shows items oldest first with their fields', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([
            item('SM-1001', streetlight, group: 'Infrastructure'),
            item('SM-1002', 'The drain on the corner is blocked', address: 'Weizmann 3'),
          ])
    ]);
    await openQueue(tester);

    expect(find.text('Work Queue – Triage'), findsOneWidget);
    final first = tester.getTopLeft(find.text('SM-1001'));
    final second = tester.getTopLeft(find.text('SM-1002'));
    expect(first.dy, lessThan(second.dy));
    expect(find.text('In triage'), findsNWidgets(2));
    final sent = formatTime(DateTime.parse('2026-12-12T13:59:00+00:00'));
    expect(find.text('Sent: $sent'), findsNWidgets(2));
    expect(find.text('Infrastructure'), findsOneWidget);
    expect(find.text('Not sure'), findsOneWidget);
    expect(find.text('Herzl 12'), findsOneWidget);
    expect(find.text('Weizmann 3'), findsOneWidget);
    expect(find.text(streetlight), findsOneWidget);
  });

  // AC-F4.4: nothing waiting.
  testWidgets('empty queue shows the empty text', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([])]);
    await openQueue(tester, department: 'Roads');
    expect(find.text('No reports in your queue'), findsOneWidget);

    // Pull-down works on the empty screen too.
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(queueCalls, 2);
  });

  // AC-F4.5: Refresh shows a report sent meanwhile, at the end.
  testWidgets('refresh shows a new report', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([item('SM-1001', streetlight)]),
      () => json([item('SM-1001', streetlight), item('SM-1002', 'A new pothole on the road')]),
    ]);
    await openQueue(tester);
    expect(find.text('SM-1002'), findsNothing);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('SM-1002'), findsOneWidget);
  });

  // FR-F4.3: many quick taps - one load at a time, one more after it.
  testWidgets('refresh many taps makes one request', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([item('SM-1001', streetlight)])]);
    await openQueue(tester);
    expect(queueCalls, 1);

    // The answer is held back, so all five taps land while one load runs.
    final answer = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      queueCalls++;
      return answer.future;
    });
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Refresh'));
    }
    await tester.pump();
    expect(queueCalls, 2); // the first load + one refresh running
    answer.complete(json([item('SM-1001', streetlight)]));
    await tester.pumpAndSettle();
    expect(queueCalls, 3); // + exactly one queued load
  });

  // AC-F4.6: first load fails - message and Try again; Try again then works.
  testWidgets('queue load failure shows Try again', (WidgetTester tester) async {
    ApiService.client = fakeServer([noNetwork, () => json([item('SM-1001', streetlight)])]);
    await openQueue(tester);
    expect(find.text(ApiService.cannotLoadQueue), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('SM-1001'), findsOneWidget);
    expect(find.text(ApiService.cannotLoadQueue), findsNothing);
  });

  // AC-F4.6: a failed refresh keeps the queue under the banner.
  testWidgets('failed refresh keeps the queue under a banner', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([item('SM-1001', streetlight)]), noNetwork]);
    await openQueue(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not refresh – showing the queue as of'), findsOneWidget);
    expect(find.text('SM-1001'), findsOneWidget);
  });

  // Scrolled down, then a failed refresh: the banner is still on screen.
  testWidgets('banner is seen when the queue is scrolled down', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([for (var i = 1; i <= 30; i++) item('SM-${1000 + i}', streetlight)]),
      noNetwork,
    ]);
    await openQueue(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('SM-1001').hitTestable(), findsNothing); // really scrolled

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not refresh').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Try again').hitTestable(), findsOneWidget);
  });

  // An empty queue and then a failed refresh: the banner and still the text.
  testWidgets('empty queue with a failed refresh keeps the empty text', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([]), noNetwork]);
    await openQueue(tester);
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not refresh'), findsOneWidget);
    expect(find.text('No reports in your queue'), findsOneWidget);
  });

  // Section 8: the server's own error, and an answer in an unexpected shape.
  testWidgets('server error shows Try again', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json({'detail': 'boom'}, 500)]);
    await openQueue(tester);
    expect(find.text(ApiService.serverError), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('a broken answer shows Try again, not a crash', (WidgetTester tester) async {
    ApiService.client = fakeServer([
      () => json([
            {'ticket': 'SM-1001', 'status': null}
          ])
    ]);
    await openQueue(tester);
    expect(find.text(ApiService.serverError), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // AC-F4.7: sign-in expired - Sign in with the message; Back does not return.
  testWidgets('expired sign-in on the queue opens Sign in', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json({'detail': 'Please sign in again'}, 401)]);
    await openQueue(tester);
    expect(find.text(ApiService.signInExpired), findsOneWidget);
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
  });

  // Section 8: a staff account without a department.
  testWidgets('staff without a department see the plain title', (WidgetTester tester) async {
    ApiService.client = fakeServer([() => json([])]);
    await openQueue(tester, department: null);
    expect(find.text('Work Queue'), findsOneWidget);
    expect(find.text('No reports in your queue'), findsOneWidget);
  });

  // NFR-F4.4: each item is one screen-reader unit with everything in it.
  testWidgets('queue item is one screen-reader unit', (WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    ApiService.client = fakeServer([() => json([item('SM-1001', streetlight)])]);
    await openQueue(tester);
    final sent = formatTime(DateTime.parse('2026-12-12T13:59:00+00:00'));
    expect(
      find.semantics.byLabel('SM-1001, In triage, sent $sent, Not sure, Herzl 12, $streetlight'),
      findsOne,
    );
    handle.dispose();
  });

  // NFR-F4.6: Hebrew text right to left.
  testWidgets('hebrew text in the queue is right to left', (WidgetTester tester) async {
    const hebrew = 'הפנס ליד בניין 12 שבור!';
    ApiService.client = fakeServer([() => json([item('SM-1001', hebrew, address: 'הרצל 12')])]);
    await openQueue(tester);
    expect(tester.widget<Text>(find.text(hebrew)).textDirection, TextDirection.rtl);
    // The address has its own direction, so a long one is cut at its own end.
    final address = tester.widget<Text>(find.text('הרצל 12'));
    expect(address.textDirection, TextDirection.rtl);
    expect(address.maxLines, 1);
  });

  // NFR-F4.4: largest text on a small phone - title whole, nothing overflows.
  testWidgets('queue fits at the largest text size', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    ApiService.client = fakeServer([
      () => json([
            item('SM-1001', streetlight, status: 'In progress', group: 'Safety hazard',
                address: 'A very long street name ' * 4),
          ]),
      noNetwork,
    ]);
    await openQueue(tester);
    final title = tester.renderObject<RenderParagraph>(find.text('Work Queue – Triage'));
    expect(title.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);

    // The banner at this size too.
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not refresh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The refresh bar keeps its space: the items do not move.
  testWidgets('refresh bar does not move the queue', (WidgetTester tester) async {
    final slow = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      queueCalls++;
      if (queueCalls == 1) return Future.value(json([item('SM-1001', streetlight)]));
      return slow.future;
    });
    await openQueue(tester);
    final before = tester.getTopLeft(find.text('SM-1001'));

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.getTopLeft(find.text('SM-1001')), before);

    slow.complete(json([item('SM-1001', streetlight)]));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('SM-1001')), before);
  });

  // NFR-F4.5: landscape, many long items - scrolls, no overflow.
  testWidgets('queue fits in landscape', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    ApiService.client = fakeServer([
      () => json([for (var i = 1; i <= 30; i++) item('SM-${1000 + i}', 'word ' * 60)]),
    ]);
    await openQueue(tester);
    await tester.fling(find.byType(ListView), const Offset(0, -2000), 3000);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
