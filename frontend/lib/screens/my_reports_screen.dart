import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../navigation.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'new_report_screen.dart';
import 'report_details_screen.dart';
import 'sign_in_screen.dart';

// The resident's area: their reports, newest first.
class MyReportsScreen extends StatefulWidget {
  final Session session;

  const MyReportsScreen({super.key, required this.session});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

// RouteAware: didPopNext() runs when a screen above this one closes.
class _MyReportsScreenState extends State<MyReportsScreen> with RouteAware {
  List<ReportSummary>? _reports; // null = never loaded yet
  DateTime? _loadedAt; // when _reports was loaded (for the banner)
  String? _error; // the last load failed with this message
  bool _loading = false;
  bool _loadAgain = false; // a load was asked for while one was running

  @override
  void initState() {
    super.initState();
    // setState is not allowed inside initState, so the first load sets the
    // flag directly and starts the loop itself.
    _loading = true;
    _runLoads();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // Back from Confirmation (Done or Back), Details or New Report: reload,
  // so a report just sent is on top without the resident refreshing.
  @override
  void didPopNext() => _load();

  // One load at a time. A load asked for meanwhile is not dropped: it runs
  // right after, so the newest answer always wins (a report sent while the
  // first load was still running still appears).
  Future<void> _load() async {
    if (_loading) {
      _loadAgain = true;
      return;
    }
    setState(() => _loading = true);
    await _runLoads();
  }

  Future<void> _runLoads() async {
    do {
      _loadAgain = false;
      try {
        final reports = await ApiService.listReports(widget.session.token);
        if (!mounted) return;
        setState(() {
          _reports = reports;
          _loadedAt = DateTime.now();
          _error = null;
        });
      } on SignInExpired {
        if (!mounted) return;
        goToSignInExpired(context);
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (_) {
        if (!mounted) return;
        setState(() => _error = ApiService.serverError);
      }
    } while (_loadAgain);
    if (mounted) setState(() => _loading = false);
  }

  void _openNewReport() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NewReportScreen(session: widget.session)),
    );
  }

  void _openDetails(ReportSummary report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailsScreen(session: widget.session, ticket: report.ticket),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // scaleDown: with very large text the title shrinks to fit beside the
        // buttons instead of being cut to "My R...".
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text('My Reports'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _load,
          ),
          TextButton(
            onPressed: () => signOut(context, widget.session),
            child: const Text('Sign out'),
          ),
        ],
        // A thin bar while a list is already shown and a refresh runs. Its
        // space is always kept (only hidden), so the list never jumps.
        bottom: _reports != null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                // Idle: an empty space of the same height (an invisible bar
                // would keep animating).
                child: _loading ? const LinearProgressIndicator() : const SizedBox(height: 4),
              )
            : null,
      ),
      // Pull down to reload - in every state, also empty or failed.
      body: RefreshIndicator(onRefresh: _load, child: _body()),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewReport,
        icon: const Icon(Icons.add),
        label: const Text('New report'),
      ),
    );
  }

  Widget _body() {
    final reports = _reports;
    // AlwaysScrollableScrollPhysics: pull-down works even when the content is short.
    const physics = AlwaysScrollableScrollPhysics();
    // No list yet and a load running (the first one, or Try again after a
    // failure): a spinner, so the tap visibly did something.
    if (reports == null && (_error == null || _loading)) {
      return ListView(physics: physics, children: const [
        SizedBox(height: 160),
        Center(child: CircularProgressIndicator(semanticsLabel: 'Loading your reports')),
      ]);
    }
    // First load failed: the message and Try again.
    if (reports == null) {
      return ListView(physics: physics, padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 80),
        _Message(text: _error!, onRetry: _load),
      ]);
    }
    if (reports.isEmpty && _error == null) {
      return ListView(physics: physics, padding: const EdgeInsets.all(24), children: const [
        SizedBox(height: 80),
        Text('No reports yet', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
      ]);
    }
    return ListView(
      physics: physics,
      // Room at the bottom so the "New report" button never hides the last row.
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        // A failed refresh keeps the list, saying since when it is not current.
        if (_error != null) _StaleBanner(loadedAt: _loadedAt!, onRetry: _load),
        // Empty, and a refresh failed: the banner and still "No reports yet".
        if (reports.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 80, 24, 0),
            child: Text('No reports yet', textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
          ),
        for (final report in reports) ...[
          _ReportRow(report: report, onTap: () => _openDetails(report)),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

// A message with a Try again button.
class _Message extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _Message({required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}

// "Could not refresh – showing your reports as of 15:59  [Try again]"
class _StaleBanner extends StatelessWidget {
  final DateTime loadedAt;
  final VoidCallback onRetry;

  const _StaleBanner({required this.loadedAt, required this.onRetry});

  // "15:59" today; the full date otherwise (an app left open overnight).
  static String _asOf(DateTime time) {
    final now = DateTime.now();
    final sameDay = time.year == now.year && time.month == now.month && time.day == now.day;
    return sameDay ? formatClock(time) : formatTime(time);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      color: colors.errorContainer,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Could not refresh – showing your reports as of ${_asOf(loadedAt)}',
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

// One report: ticket and status, two lines of text, last change.
class _ReportRow extends StatelessWidget {
  final ReportSummary report;
  final VoidCallback onTap;

  const _ReportRow({required this.report, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastChange = formatTime(report.updatedAt);
    // One button for the screen reader, read as "ticket, status, last change, text".
    return Semantics(
      button: true,
      label: '${report.ticket}, ${report.status}, last change $lastChange, ${report.description}',
      excludeSemantics: true,
      // excludeSemantics also hides the InkWell's tap from screen readers,
      // so the row's own semantics carry it.
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wrap: with very large text the status moves to the next line
              // instead of being cut off.
              // Full width, so spaceBetween puts the status at the right edge.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(report.ticket, style: theme.textTheme.titleMedium),
                    // The status is always a word, never a colour alone.
                    Text(report.status, style: TextStyle(color: theme.colorScheme.primary)),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: Text(
                  report.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: directionOf(report.description),
                ),
              ),
              const SizedBox(height: 4),
              Text('Last change: $lastChange', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
