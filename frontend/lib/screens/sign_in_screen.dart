import 'dart:async';

import 'package:flutter/material.dart';

import '../models/session.dart';
import '../services/api_service.dart';
import 'my_reports_screen.dart';
import 'work_queue_screen.dart';

// The first screen: email + password; opens the resident or the staff area.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  // Controllers hold what is typed in each field.
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false; // true while waiting for the server: spinner, button locked
  String? _error; // the message under the fields, or null for none

  @override
  void dispose() {
    // Controllers hold resources; free them when the screen goes away.
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // Checked here, before any request: an empty form never reaches the server.
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email and password');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = await ApiService.login(email, password);
      // After an await the screen may be gone; only then is context unsafe.
      if (!mounted) return;
      // pushReplacement: the area replaces Sign in, so Back cannot return here.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => session.isStaff
              ? WorkQueueScreen(session: session)
              : MyReportsScreen(session: session),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SmartMoked')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress, // the keyboard with "@"
              autocorrect: false,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true, // hides what is typed
              onSubmitted: (_) => _loading ? null : _signIn(),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                // onPressed null = button disabled: no second request while waiting.
                onPressed: _loading ? null : _signIn,
                child: _loading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Shared by both areas: tell the server (without waiting for it) and go back
// to Sign in at once, so signing out works even when the server is off.
void signOut(BuildContext context, Session session) {
  // unawaited: start the request but do not wait up to 10 s for an answer.
  unawaited(ApiService.logout(session.token));
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => const SignInScreen()),
  );
}
