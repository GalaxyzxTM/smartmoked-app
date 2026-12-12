import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'sign_in_screen.dart';

// One report in full: what the resident wrote, its status, and staff notes.
class ReportDetailsScreen extends StatefulWidget {
  final Session session;
  final String ticket;

  const ReportDetailsScreen({super.key, required this.session, required this.ticket});

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  ReportDetails? _report;
  String? _error; // a load failed: message + Try again
  bool _notFound = false; // not this resident's, or missing: Back only
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // setState is not allowed inside initState: set the flag directly.
    _loading = true;
    _fetch();
  }

  // Try again.
  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final report = await ApiService.getReport(widget.session.token, widget.ticket);
      if (!mounted) return;
      setState(() => _report = report);
    } on SignInExpired {
      if (!mounted) return;
      goToSignInExpired(context);
      return;
    } on ReportNotFound {
      if (mounted) setState(() => _notFound = true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = ApiService.serverError);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.ticket)),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final errorStyle = TextStyle(color: Theme.of(context).colorScheme.error);
    if (_notFound) {
      // Trying again cannot help here, so only Back is offered.
      return _centered([
        Semantics(
          liveRegion: true,
          child: Text(ApiService.reportNotFound, style: errorStyle, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
      ]);
    }
    if (_error != null) {
      return _centered([
        Semantics(
          liveRegion: true,
          child: Text(_error!, style: errorStyle, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _loading ? null : _load, child: const Text('Try again')),
      ]);
    }
    final report = _report;
    if (report == null) {
      return const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading the report'));
    }

    final theme = Theme.of(context);
    const notAssigned = 'Not assigned yet';
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Field('Status', report.status),
          _Field('Sent', formatTime(report.createdAt)),
          _Field('Last change', formatTime(report.updatedAt)),
          const SizedBox(height: 16),
          Text('What you wrote', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Text(report.description, textDirection: directionOf(report.description)),
          ),
          const SizedBox(height: 16),
          _Field('Address', report.address),
          _Field('Group', report.group),
          _Field('Category', report.category ?? notAssigned),
          _Field('Department', report.department ?? notAssigned),
          const SizedBox(height: 16),
          Text('Notes from staff', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          if (report.notes.isEmpty) const Text('No notes from staff yet'),
          for (final note in report.notes)
            Card(
              child: ListTile(
                title: Text(note.text, textDirection: directionOf(note.text)),
                subtitle: Text(formatTime(note.createdAt)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _centered(List<Widget> children) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

// "Label    value" on one line; the value wraps when long.
class _Field extends StatelessWidget {
  final String label;
  final String value;

  const _Field(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shares of the width, not fixed pixels: with large text the label
          // wraps between words instead of breaking mid-word.
          Expanded(flex: 2, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          const SizedBox(width: 8),
          Expanded(flex: 5, child: Text(value, textDirection: directionOf(value))),
        ],
      ),
    );
  }
}
