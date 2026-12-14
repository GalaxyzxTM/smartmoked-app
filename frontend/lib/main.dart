import 'package:flutter/material.dart';

import 'navigation.dart';
import 'screens/sign_in_screen.dart';
import 'theme.dart';

// Entry point: Flutter starts here and draws SmartMokedApp.
void main() {
  runApp(const SmartMokedApp());
}

// The root widget: app-wide settings (title, colours) and the first screen.
// Every user starts on Sign in; their role decides where they go next.
class SmartMokedApp extends StatelessWidget {
  const SmartMokedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartMoked',
      // The app's colours, cards, fields and buttons all come from theme.dart.
      theme: buildAppTheme(),
      // No "DEBUG" ribbon over the gradient headers.
      debugShowCheckedModeBanner: false,
      navigatorObservers: [routeObserver],
      home: const SignInScreen(),
    );
  }
}
