import 'package:flutter/material.dart';

import '../models/session.dart';
import 'sign_in_screen.dart';

// The staff area: the title names the staff member's department.
// The list of the department's reports is added with Work Queue (F4).
class WorkQueueScreen extends StatelessWidget {
  final Session session;

  const WorkQueueScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // A staff account without a department shows the plain title, never "null".
        // scaleDown: with very large text the title shrinks instead of hiding
        // the department name.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            session.department == null ? 'Work Queue' : 'Work Queue – ${session.department}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => signOut(context, session),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: const Center(child: Text('Reports for your department will appear here.')),
    );
  }
}
