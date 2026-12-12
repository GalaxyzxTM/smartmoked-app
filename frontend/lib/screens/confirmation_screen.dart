import 'package:flutter/material.dart';

// Shown after a report was saved: the ticket number is the resident's proof.
// It replaced New Report, so Done and Back both return to My Reports and the
// report can never be sent again from here.
class ConfirmationScreen extends StatelessWidget {
  final String ticket;

  const ConfirmationScreen({super.key, required this.ticket});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Report sent')),
      body: Center(
        // Scrolls on a small screen or in landscape instead of overflowing.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(Icons.check_circle, size: 64, color: colors.primary),
              const SizedBox(height: 16),
              Text(ticket, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text('Sent to the triage team'),
              const SizedBox(height: 24),
              // The urgency is not assessed yet, so the warning is always shown.
              Card(
                color: colors.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.warning_amber, color: colors.onErrorContainer),
                  title: Text(
                    'If anyone is at risk, call emergency services now',
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
