import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/report.dart';
import '../models/session.dart';

// A failure the screen can show as it is: the message is already user text.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
}

// The server no longer accepts the token (signed out, or the server restarted):
// the screen sends the user back to Sign in.
class SignInExpired implements Exception {
  const SignInExpired();
}

// The report does not exist, or is not this resident's (the server answers
// both the same way): Report Details offers only Back.
class ReportNotFound implements Exception {
  const ReportNotFound();
}

// The only class that talks to the server. Screens call these methods and
// never build URLs or read status codes themselves.
class ApiService {
  // The HTTP client every request goes through. Tests replace it with a fake
  // (MockClient from package:http/testing.dart) so no real server is needed.
  static http.Client client = http.Client();

  // A dead network ends in a message after 8 s, not an endless spinner
  // (8 s, so the "within 10 seconds" promise in the PRD always holds).
  static const Duration _timeout = Duration(seconds: 8);

  static const String cannotConnect = 'Cannot connect – check your connection and try again';
  static const String wrongDetails = 'Email or password is incorrect';
  static const String serverError = 'Something went wrong – try again';
  static const String reportNotSent = 'No connection – your report was not sent';
  static const String signInExpired = 'Your sign-in has expired – please sign in again';
  static const String cannotLoadReports = 'Cannot load your reports – check your connection';
  static const String cannotLoadReport = 'Cannot load this report – check your connection';
  static const String reportNotFound = 'This report was not found';
  static const String cannotLoadQueue = 'Cannot load the queue – check your connection';

  // GET with the token; turns every failure into the right exception.
  // Returns the decoded JSON of a 200 answer.
  static Future<dynamic> _get(String path, String token, String noAnswerMessage) async {
    final http.Response response;
    try {
      response = await client
          .get(Uri.parse('$serverUrl$path'), headers: {'Authorization': 'Bearer $token'})
          .timeout(_timeout);
    } catch (_) {
      throw ApiException(noAnswerMessage);
    }
    if (response.statusCode == 401) throw const SignInExpired();
    if (response.statusCode == 404) throw const ReportNotFound();
    if (response.statusCode != 200) throw const ApiException(serverError);
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  // GET /complaints -> the resident's reports, newest first.
  static Future<List<ReportSummary>> listReports(String token) async {
    final json = await _get('/complaints', token, cannotLoadReports);
    try {
      return [
        for (final row in json as List<dynamic>) ReportSummary.fromJson(row as Map<String, dynamic>),
      ];
    } catch (_) {
      throw const ApiException(serverError);
    }
  }

  // GET /complaints/{ticket} -> one report in full.
  static Future<ReportDetails> getReport(String token, String ticket) async {
    // encodeComponent: the ticket is put into the URL safely, whatever it holds.
    final json = await _get('/complaints/${Uri.encodeComponent(ticket)}', token, cannotLoadReport);
    try {
      return ReportDetails.fromJson(json as Map<String, dynamic>);
    } catch (_) {
      throw const ApiException(serverError);
    }
  }

  // GET /queue -> the staff member's department queue, oldest first.
  static Future<List<QueueItem>> listQueue(String token) async {
    final json = await _get('/queue', token, cannotLoadQueue);
    try {
      return [
        for (final row in json as List<dynamic>) QueueItem.fromJson(row as Map<String, dynamic>),
      ];
    } catch (_) {
      throw const ApiException(serverError);
    }
  }

  // A random id for one report. Sent with every try of the same report, so a
  // retry after a lost answer gets the first ticket back instead of a copy.
  static String newRequestId() {
    final random = Random.secure();
    return List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }

  // POST /complaints -> the ticket number (e.g. SM-1001).
  // Throws SignInExpired for 401, ApiException with the message otherwise.
  static Future<String> createReport({
    required String token,
    required String description,
    required String address,
    required String group,
    required String requestId,
  }) async {
    final http.Response response;
    try {
      response = await client
          .post(
            Uri.parse('$serverUrl/complaints'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'description': description,
              'address': address,
              'group': group,
              'request_id': requestId,
            }),
          )
          .timeout(_timeout);
    } catch (_) {
      throw const ApiException(reportNotSent);
    }

    // 201 = created now; 200 = this report was already saved (a retry).
    if (response.statusCode == 201 || response.statusCode == 200) {
      try {
        return jsonDecode(utf8.decode(response.bodyBytes))['ticket'] as String;
      } catch (_) {
        throw const ApiException(serverError);
      }
    }
    if (response.statusCode == 401) {
      throw const SignInExpired();
    }
    throw const ApiException(serverError);
  }

  // POST /login -> a Session, or an ApiException with the message to show.
  static Future<Session> login(String email, String password) async {
    final http.Response response;
    try {
      response = await client
          .post(
            Uri.parse('$serverUrl/login'),
            // Tells the server the body is JSON (without it FastAPI answers 422).
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(_timeout);
    } catch (_) {
      // No answer at all - timeout, no network, server off, wrong address,
      // or any other failure on the way: the request never got a reply.
      throw const ApiException(cannotConnect);
    }

    if (response.statusCode == 200) {
      try {
        // utf8.decode(bodyBytes): read the reply as UTF-8 whatever its header says.
        return Session.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
      } catch (_) {
        // A reply in an unexpected shape is the server's fault, not the user's.
        throw const ApiException(serverError);
      }
    }
    if (response.statusCode == 401) {
      throw const ApiException(wrongDetails);
    }
    throw const ApiException(serverError);
  }

  // POST /logout: asks the server to forget the token. Errors are ignored on
  // purpose - signing out in the app must work even with the server off.
  static Future<void> logout(String token) async {
    try {
      await client
          .post(
            Uri.parse('$serverUrl/logout'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(_timeout);
    } catch (_) {
      // Server unreachable: the token dies anyway when the server restarts.
    }
  }
}
