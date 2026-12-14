import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/session.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/text_limit.dart';
import '../widgets/design.dart';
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
    // Light status-bar icons: they sit on the dark gradient, not on an app bar.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        // One scroll view for the whole page: on a small screen, in landscape or
        // with the keyboard open, everything scrolls instead of overflowing.
        body: SingleChildScrollView(
          child: Column(
            children: [
              const _Hero(),
              // Pulled up so the card overlaps the bottom of the gradient. The
              // space it leaves below serves as the page's bottom margin.
              Transform.translate(
                offset: const Offset(0, -44),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                          child: _form(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _form() {
    // AutofillGroup: lets a password manager fill both fields together.
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Welcome back',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
          const SizedBox(height: 4),
          const Text(
            'Residents and city staff use the same sign-in',
            style: TextStyle(fontSize: 13.5, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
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
              prefixIcon: const Icon(Icons.lock_outline_rounded),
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
          // MessageBox is a live region: screen readers read it when it appears.
          if (_error != null) ...[
            MessageBox(_error!),
            const SizedBox(height: 16),
          ],
          BrandButton(
            // onPressed null = button disabled: no second request while waiting.
            onPressed: _loading ? null : _signIn,
            child: _loading ? const ButtonSpinner('Signing in') : const Text('Sign in'),
          ),
        ],
      ),
    );
  }
}

// The top of Sign in: the gradient with the pulse rings, the logo, the name
// and one line on what the app is for.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    // No app bar here, so the gradient runs under the status bar and the
    // content starts below it.
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppGradients.header),
        child: Stack(
          children: [
            const Positioned(right: -90, top: -110, child: HeaderRing(size: 280)),
            const Positioned(right: -30, top: -50, child: HeaderRing(size: 170)),
            const Positioned(left: -70, bottom: -40, child: HeaderRing(size: 200)),
            SizedBox(
              width: double.infinity,
              child: Padding(
                // The bottom 44 px are covered by the card.
                padding: EdgeInsets.fromLTRB(24, top + 40, 24, 44 + 36),
                child: const Column(
                  children: [
                    _Logo(),
                    SizedBox(height: 16),
                    Text(
                      'SmartMoked',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Report a city problem. Follow it to the fix.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: Color(0xD9FFFFFF)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// A white pin tile inside a see-through frame.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(26),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: softShadow(opacity: 0.3),
        ),
        child: const Icon(Icons.location_on_rounded, color: AppColors.blue, size: 32),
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
