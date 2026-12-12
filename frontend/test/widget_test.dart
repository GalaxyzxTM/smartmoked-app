import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:smartmoked/main.dart';
import 'package:smartmoked/services/api_service.dart';

// A fake server: answers /login with the given status and JSON body, and
// counts the sign-in requests. The My Reports list (loaded after a resident
// signs in) is empty and not counted.
int requestCount = 0;

MockClient fakeServer(int status, Map<String, dynamic> body) {
  return MockClient((request) async {
    if (request.url.path == '/complaints' || request.url.path == '/queue') {
      return http.Response('[]', 200);
    }
    requestCount++;
    return http.Response(jsonEncode(body), status);
  });
}

// Types into the two fields and taps Sign in.
Future<void> signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.widgetWithText(TextField, 'Email'), email);
  await tester.enterText(find.widgetWithText(TextField, 'Password'), password);
  final button = find.widgetWithText(FilledButton, 'Sign in');
  // Scroll to it, as a user would on a small screen, and tap at once (a later
  // frame would scroll back to the text cursor of the focused field).
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle(); // wait for the request and the screen change
}

void main() {
  setUp(() => requestCount = 0);

  testWidgets('app starts on the Sign in screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartMokedApp());

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  // AC-13.4: an empty form shows a message and sends nothing to the server.
  testWidgets('empty fields show a message', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {});
    await tester.pumpWidget(const SmartMokedApp());

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump(); // rebuild after setState

    expect(find.text('Enter your email and password'), findsOneWidget);
    expect(requestCount, 0);
  });

  // AC-13.4: one empty field, or an email of spaces only, is also refused.
  testWidgets('one empty field shows a message', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, '   ', 'demo1234');

    expect(find.text('Enter your email and password'), findsOneWidget);
    expect(requestCount, 0);
  });

  // AC-13.1: a resident lands in My Reports.
  testWidgets('resident opens My Reports', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {'token': 't1', 'role': 'resident', 'department': null});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    expect(find.text('My Reports'), findsOneWidget);
  });

  // AC-13.1b: staff land in Work Queue with their department in the title.
  testWidgets('staff open Work Queue with the department', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {'token': 't2', 'role': 'staff', 'department': 'Triage'});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'triage@smartmoked.test', 'demo1234');

    expect(find.text('Work Queue – Triage'), findsOneWidget);
  });

  // AC-13.2: a 401 from the server shows the shared message and stays on Sign in.
  testWidgets('wrong details show the shared message', (WidgetTester tester) async {
    ApiService.client = fakeServer(401, {'detail': 'Email or password is incorrect'});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'resident1@smartmoked.test', 'wrong');

    expect(find.text('Email or password is incorrect'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  // AC-13.3: no answer from the server shows "Cannot connect" and no crash.
  testWidgets('no server shows Cannot connect', (WidgetTester tester) async {
    ApiService.client = MockClient((request) async {
      throw http.ClientException('Connection refused');
    });
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    expect(find.text(ApiService.cannotConnect), findsOneWidget);
  });

  // Edge case: Enter on the password field and a tap together send one request.
  testWidgets('double submit sends one request', (WidgetTester tester) async {
    ApiService.client = fakeServer(401, {});
    await tester.pumpWidget(const SmartMokedApp());

    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.test');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'x');
    await tester.testTextInput.receiveAction(TextInputAction.done); // Enter
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in')); // tap, same frame
    await tester.pumpAndSettle();

    expect(requestCount, 1);
  });

  // Edge case: after a successful sign-in the button stays locked while the
  // next screen slides in, so a second tap cannot sign in twice.
  testWidgets('double tap on success signs in once', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {'token': 't1', 'role': 'resident', 'department': null});
    await tester.pumpWidget(const SmartMokedApp());

    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'resident1@smartmoked.test');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'demo1234');
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(requestCount, 1);
    expect(find.text('My Reports'), findsOneWidget);
  });

  // Layout: a phone in landscape with the keyboard open (only ~160 px left)
  // must scroll, not overflow. An overflow is an error and fails this test.
  testWidgets('sign in fits in landscape with the keyboard open', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;
    tester.view.viewInsets = const FakeViewPadding(bottom: 240); // the keyboard
    addTearDown(tester.view.reset);
    ApiService.client = fakeServer(401, {});

    await tester.pumpWidget(const SmartMokedApp());
    await signIn(tester, 'resident1@smartmoked.test', 'wrong'); // error line too

    expect(tester.takeException(), isNull);
    expect(requestCount, 1); // the button was reachable and really tapped
  });

  // AC-13.5: Sign out tells the server (with the token) and opens Sign in;
  // Back cannot return to My Reports.
  testWidgets('sign out opens Sign in and tells the server', (WidgetTester tester) async {
    final logouts = <String?>[];
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/logout') {
        logouts.add(request.headers['Authorization']);
        return http.Response('', 204);
      }
      if (request.url.path == '/complaints') return http.Response('[]', 200);
      return http.Response(jsonEncode({'token': 't1', 'role': 'resident', 'department': null}), 200);
    });
    await tester.pumpWidget(const SmartMokedApp());
    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    await tester.tap(find.text('Sign out'));
    await tester.tap(find.text('Sign out'), warnIfMissed: false); // a quick second tap
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.text(ApiService.signInExpired), findsNothing);
    expect(logouts, ['Bearer t1']); // once, with the token
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
  });

  // AC-13.6: with the server off, Sign out still opens Sign in.
  testWidgets('sign out works with the server off', (WidgetTester tester) async {
    var signedIn = false;
    ApiService.client = MockClient((request) async {
      if (signedIn) throw http.ClientException('Connection refused');
      if (request.url.path == '/login') signedIn = true;
      if (request.url.path == '/complaints') return http.Response('[]', 200);
      return http.Response(jsonEncode({'token': 't1', 'role': 'resident', 'department': null}), 200);
    });
    await tester.pumpWidget(const SmartMokedApp());
    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Sign out while the list is still loading: the late answer (401, because
  // the token is gone) must not turn into "Your sign-in has expired".
  testWidgets('sign out during a load shows no expired message', (WidgetTester tester) async {
    var listCalls = 0;
    final slowList = Completer<http.Response>();
    ApiService.client = MockClient((request) {
      if (request.url.path == '/logout') return Future.value(http.Response('', 204));
      if (request.url.path == '/complaints') {
        listCalls++;
        return listCalls == 1 ? Future.value(http.Response('[]', 200)) : slowList.future;
      }
      return Future.value(
          http.Response(jsonEncode({'token': 't1', 'role': 'resident', 'department': null}), 200));
    });
    await tester.pumpWidget(const SmartMokedApp());
    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pump();
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    slowList.complete(http.Response('{"detail": "Please sign in again"}', 401));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.text(ApiService.signInExpired), findsNothing);
  });

  // Edge case: 8 s without an answer shows "Cannot connect" and frees the button.
  testWidgets('no answer in 8 seconds shows Cannot connect', (WidgetTester tester) async {
    ApiService.client = MockClient((request) => Completer<http.Response>().future);
    await tester.pumpWidget(const SmartMokedApp());

    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'resident1@smartmoked.test');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'demo1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump(const Duration(seconds: 7));
    expect(find.text(ApiService.cannotConnect), findsNothing); // still waiting
    await tester.pump(const Duration(seconds: 2));

    expect(find.text(ApiService.cannotConnect), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  // Edge case: a server error shows the general message.
  testWidgets('server error shows Something went wrong', (WidgetTester tester) async {
    ApiService.client = fakeServer(500, {'detail': 'boom'});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'resident1@smartmoked.test', 'demo1234');

    expect(find.text(ApiService.serverError), findsOneWidget);
  });

  // Edge case: a staff account without a department never shows "null".
  testWidgets('staff without a department see Work Queue', (WidgetTester tester) async {
    ApiService.client = fakeServer(200, {'token': 't2', 'role': 'staff', 'department': null});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'triage@smartmoked.test', 'demo1234');

    expect(find.text('Work Queue'), findsOneWidget);
  });

  // NFR-F1.5: the eye button shows and hides the password.
  testWidgets('eye button shows and hides the password', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartMokedApp());
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'demo1234');
    bool hidden() => tester
        .widget<TextField>(find.widgetWithText(TextField, 'Password'))
        .obscureText;

    expect(hidden(), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(hidden(), isTrue);
  });

  // Largest system text on a common phone: Sign in (with a message) and the
  // staff screen's title bar overflow nowhere.
  testWidgets('sign in fits at the largest text size', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    ApiService.client = fakeServer(401, {});

    await tester.pumpWidget(const SmartMokedApp());
    await signIn(tester, 'resident1@smartmoked.test', 'wrong');
    expect(tester.takeException(), isNull);

    ApiService.client = fakeServer(200, {'token': 't2', 'role': 'staff', 'department': 'Triage'});
    await signIn(tester, 'triage@smartmoked.test', 'demo1234');
    expect(find.text('Work Queue – Triage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Human-type fix: typing again clears an old message.
  testWidgets('typing clears the old message', (WidgetTester tester) async {
    ApiService.client = fakeServer(401, {});
    await tester.pumpWidget(const SmartMokedApp());

    await signIn(tester, 'resident1@smartmoked.test', 'wrong');
    expect(find.text('Email or password is incorrect'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'demo');
    await tester.pump();
    expect(find.text('Email or password is incorrect'), findsNothing);
  });
}
