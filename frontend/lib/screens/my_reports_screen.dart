import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../navigation.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/design.dart';
import '../widgets/load_states.dart';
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
    final count = _reports?.length ?? 0;
    return Scaffold(
      appBar: brandAppBar(
        toolbarHeight: 84,
        // scaleDown: with very large text the title shrinks to fit beside the
        // buttons instead of being cut to "My R...".
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'My Reports',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              // Only once there is something to count.
              if (count > 0)
                Text(
                  '$count ${count == 1 ? 'report' : 'reports'} · newest first',
                  style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.8)),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _load,
            style: IconButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(width: 8),
          // A plain TextButton with an icon row inside, so it stays one button
          // with the words "Sign out".
          TextButton(
            onPressed: () => signOut(context, widget.session),
            style: headerButtonStyle(),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.logout_rounded, size: 16),
                SizedBox(width: 6),
                Text('Sign out'),
              ],
            ),
          ),
          const SizedBox(width: 12),
        ],
        // A thin bar while a list is already shown and a refresh runs. Its
        // space is always kept (only hidden), so the list never jumps.
        bottom: _reports != null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                // Idle: an empty space of the same height (an invisible bar
                // would keep animating).
                child: _loading
                    ? const LinearProgressIndicator(
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      )
                    : const SizedBox(height: 4),
              )
            : null,
      ),
      body: Column(
        children: [
          // A failed refresh keeps the list, saying since when it is not
          // current; pinned above the list, so it is seen even when scrolled.
          if (_error != null && _reports != null)
            StaleBanner(what: 'your reports', loadedAt: _loadedAt!, onRetry: _load),
          // Pull down to reload - in every state, also empty or failed.
          Expanded(child: RefreshIndicator(onRefresh: _load, child: _body())),
        ],
      ),
      // The button itself is see-through; the box behind it gives the
      // brand gradient and a soft blue glow.
      floatingActionButton: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.button,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.blue.withValues(alpha: 0.5),
              blurRadius: 22,
              offset: const Offset(0, 12),
              spreadRadius: -8,
            ),
          ],
        ),
        child: FloatingActionButton.extended(
          onPressed: _openNewReport,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          focusElevation: 0,
          hoverElevation: 0,
          highlightElevation: 0,
          disabledElevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          icon: const Icon(Icons.add_rounded),
          label: const Text('New report'),
        ),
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
        LoadMessage(text: _error!, onRetry: _load),
      ]);
    }
    if (reports.isEmpty && _error == null) {
      return ListView(physics: physics, padding: const EdgeInsets.all(24), children: const [
        SizedBox(height: 80),
        _NoReports(),
      ]);
    }
    return ListView(
      physics: physics,
      // Room at the bottom so the "New report" button never hides the last row.
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
      children: [
        // Empty, and a refresh failed: the banner and still "No reports yet".
        if (reports.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 66, 10, 0),
            child: _NoReports(),
          ),
        for (var i = 0; i < reports.length; i++) ...[
          if (i > 0) const SizedBox(height: 11),
          _ReportRow(report: reports[i], onTap: () => _openDetails(reports[i])),
        ],
      ],
    );
  }
}

// The empty list, the same with or without the "could not refresh" banner.
class _NoReports extends StatelessWidget {
  const _NoReports();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.inbox_outlined,
      title: 'No reports yet',
      subtitle: 'Reports you send will show up here',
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
    final lastChange = formatTime(report.updatedAt);
    // One button for the screen reader, read as "ticket, status, last change, text".
    return Semantics(
      button: true,
      label: '${report.ticket}, ${report.status}, last change $lastChange, ${report.description}',
      excludeSemantics: true,
      // excludeSemantics also hides the InkWell's tap from screen readers,
      // so the row's own semantics carry it.
      onTap: onTap,
      child: Card(
        child: InkWell(
          onTap: onTap,
          // Same corners as the card, so the tap ripple stays inside it.
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
            child: Row(
              children: [
                StatusTile(report.status),
                const SizedBox(width: 12),
                Expanded(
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
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              report.ticket,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            // The status is always a word, never a colour alone.
                            StatusPill(report.status),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: double.infinity,
                        child: Text(
                          report.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: directionOf(report.description),
                          style: const TextStyle(color: AppColors.body, height: 1.35),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.schedule_rounded, size: 14, color: AppColors.inkFaint),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              'Last change: $lastChange',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Color(0xFFC3CADB)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
