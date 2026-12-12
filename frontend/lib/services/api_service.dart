import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/session.dart';

// A failure the screen can show as it is: the message is already user text.
class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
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
