import 'package:flutter/material.dart';

// Entry point: Flutter starts here and draws SmartMokedApp.
void main() {
  runApp(const SmartMokedApp());
}

// The root widget: app-wide settings (title, colours) and the first screen.
// Screens are added feature by feature in lib/screens/.
class SmartMokedApp extends StatelessWidget {
  const SmartMokedApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartMoked',
      // One seed colour; Material derives the full colour scheme from it.
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo)),
      home: const HomeScreen(),
    );
  }
}

// Placeholder first screen until sign-in exists; shows the app's name and purpose.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SmartMoked')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'A smart complaint hotline',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20),
          ),
        ),
      ),
    );
  }
}
