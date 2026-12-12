import 'package:flutter/material.dart';

import 'navigation.dart';
import 'screens/sign_in_screen.dart';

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
      // One seed colour; Material derives the full colour scheme from it.
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo)),
      navigatorObservers: [routeObserver],
      home: const SignInScreen(),
    );
  }
}
