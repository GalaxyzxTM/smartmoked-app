import 'dart:async';

import 'package:flutter/material.dart';

import '../models/session.dart';
import '../services/api_service.dart';
import '../utils/text_limit.dart';
import 'my_reports_screen.dart';
import 'work_queue_screen.dart';

// The first screen: email + password; opens the resident or the staff area.
class SignInScreen extends StatefulWidget {
  // A message to show on arrival, e.g. "Your sign-in has expired ...".
  final String? message;

  const SignInScreen({super.key, this.message});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  // Controllers hold what is typed in each field.
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false; // true while waiting for the server: spinner, button locked
  bool _showPassword = false; // the eye button: lets the user check a typo
  String? _error; // the message under the fields, or null for none

  @override
  void initState() {
    super.initState();
    _error = widget.message;
  }

  @override
  void dispose() {
    // Controllers hold resources; free them when the screen goes away.
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Typing again means the user is fixing something: the old message goes.
  void _clearError(String _) {
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _signIn() async {
    // A second call while one is running (Enter + tap together) does nothing.
    if (_loading) return;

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

    // Once this screen is being replaced, the button stays locked: during the
    // slide animation it is still on screen and could be tapped again.
    var leaving = false;
    try {
      final session = await ApiService.login(email, password);
      // After an await the screen may be gone; only then is context unsafe.
      if (!mounted) return;
      leaving = true;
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
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      // Anything unexpected still ends in a message, never a crash.
      if (mounted) setState(() => _error = ApiService.serverError);
    } finally {
      // Unless the screen is leaving, the spinner stops and the button works again.
      if (mounted && !leaving) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SmartMoked')),
      // Center + SingleChildScrollView: on a small screen, in landscape or with
      // the keyboard open, the form scrolls instead of overflowing.
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          // AutofillGroup: lets a password manager fill both fields together.
          child: AutofillGroup(
            child: Column(
              children: [
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(labelText: 'Email'),
                  keyboardType: TextInputType.emailAddress, // the keyboard with "@"
                  textInputAction: TextInputAction.next, // keyboard key moves to Password
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  // 254 = the longest valid email; the server refuses longer.
                  // Counted in code points, the way the server counts.
                  inputFormatters: [CodePointLimit(254)],
                  onChanged: _clearError,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    suffixIcon: IconButton(
                      icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                      tooltip: _showPassword ? 'Hide password' : 'Show password',
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  obscureText: !_showPassword, // hidden unless the eye is on
                  // Even when shown, the keyboard must not capitalise, "correct"
                  // or learn the password.
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done, // keyboard key signs in
                  autofillHints: const [AutofillHints.password],
                  inputFormatters: [CodePointLimit(128)],
                  onChanged: _clearError,
                  onSubmitted: (_) => _signIn(),
                ),
                const SizedBox(height: 16),
                if (_error != null)
                  // liveRegion: screen readers read the message out when it appears.
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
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
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: 'Signing in',
                            ),
                          )
                        : const Text('Sign in'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Any screen that gets "sign-in no longer valid" (401) calls this: Sign in
// with the message, and every other screen cleared, so Back cannot return to a
// signed-in screen.
void goToSignInExpired(BuildContext context) {
  // The screen asking was already removed (the user signed out while its
  // request ran): the user is on Sign in already, without an "expired" message.
  if (ModalRoute.of(context)?.isActive == false) return;
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const SignInScreen(message: ApiService.signInExpired)),
    (_) => false,
  );
}

// Shared by both areas: tell the server (without waiting for it) and go back
// to Sign in at once, so signing out works even when the server is off.
void signOut(BuildContext context, Session session) {
  // A second tap during the slide to Sign in does nothing.
  if (ModalRoute.of(context)?.isActive == false) return;
  // unawaited: start the request but do not wait for an answer.
  unawaited(ApiService.logout(session.token));
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => const SignInScreen()),
  );
}
