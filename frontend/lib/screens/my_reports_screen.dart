import 'package:flutter/material.dart';

import '../models/session.dart';
import 'new_report_screen.dart';
import 'sign_in_screen.dart';

// The resident's area. The list of their reports is added with My Reports (F3).
class MyReportsScreen extends StatelessWidget {
  final Session session;

  const MyReportsScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Reports'),
        actions: [
          TextButton(
            onPressed: () => signOut(context, session),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: const Center(child: Text('Your reports will appear here.')),
      // push (not replace): Back from New Report returns here.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => NewReportScreen(session: session)),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New report'),
      ),
    );
  }
}
