import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import '../widgets/load_states.dart';
import 'sign_in_screen.dart';

// The staff area: the complaints the staff member's department must handle,
// oldest first. Opening one to act on it comes in a later feature.
class WorkQueueScreen extends StatefulWidget {
  final Session session;

  const WorkQueueScreen({super.key, required this.session});

  @override
  State<WorkQueueScreen> createState() => _WorkQueueScreenState();
}

class _WorkQueueScreenState extends State<WorkQueueScreen> {
  List<QueueItem>? _items; // null = never loaded yet
  DateTime? _loadedAt; // when _items was loaded (for the banner)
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

  // One load at a time; a load asked for meanwhile runs right after, so the
  // newest answer always wins (same loop as My Reports).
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
        final items = await ApiService.listQueue(widget.session.token);
        if (!mounted) return;
        setState(() {
          _items = items;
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

  @override
  Widget build(BuildContext context) {
    final department = widget.session.department;
    return Scaffold(
      appBar: AppBar(
        // A staff account without a department shows the plain title, never "null".
        // scaleDown: with very large text the title shrinks instead of hiding
        // the department name.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(department == null ? 'Work Queue' : 'Work Queue – $department'),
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
        // A thin bar while a queue is shown and a refresh runs; its space is
        // always kept, so the list never jumps.
        bottom: _items != null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: _loading ? const LinearProgressIndicator() : const SizedBox(height: 4),
              )
            : null,
      ),
      body: Column(
        children: [
          // A failed refresh over a shown queue: the banner is pinned above
          // the list, so it is seen even when the list is scrolled down.
          if (_error != null && _items != null)
            StaleBanner(what: 'the queue', loadedAt: _loadedAt!, onRetry: _load),
          // Pull down to reload - in every state, also empty or failed.
          Expanded(child: RefreshIndicator(onRefresh: _load, child: _body())),
        ],
      ),
    );
  }

  Widget _body() {
    final items = _items;
    // AlwaysScrollableScrollPhysics: pull-down works even when the content is short.
    const physics = AlwaysScrollableScrollPhysics();
    if (items == null && (_error == null || _loading)) {
      return ListView(physics: physics, children: const [
        SizedBox(height: 160),
        Center(child: CircularProgressIndicator(semanticsLabel: 'Loading the queue')),
      ]);
    }
    if (items == null) {
      return ListView(physics: physics, padding: const EdgeInsets.all(24), children: [
        const SizedBox(height: 80),
        LoadMessage(text: _error!, onRetry: _load),
      ]);
    }
    return ListView(
      physics: physics,
      children: [
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 80, 24, 0),
            child: Text('No reports in your queue',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 18)),
          ),
        for (final item in items) ...[
          _QueueRow(item: item),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

// One complaint: ticket and status, date sent, group and address, the text.
class _QueueRow extends StatelessWidget {
  final QueueItem item;

  const _QueueRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sent = formatTime(item.createdAt);
    // One unit for the screen reader, read as
    // "ticket, status, sent date, group, address, text".
    return Semantics(
      container: true,
      label: '${item.ticket}, ${item.status}, sent $sent, ${item.group}, ${item.address}, '
          '${item.description}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Wrap: with very large text the status moves to the next line.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(item.ticket, style: theme.textTheme.titleMedium),
                  // The status is always a word, never a colour alone.
                  Text(item.status, style: TextStyle(color: theme.colorScheme.primary)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text('Sent: $sent', style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(item.group, style: theme.textTheme.bodySmall),
            // The address on its own line, in its own direction: a long Hebrew
            // address is cut at its own end ("…" on its left), never at its start.
            SizedBox(
              width: double.infinity,
              child: Text(
                item.address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: directionOf(item.address),
                style: theme.textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: Text(
                item.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: directionOf(item.description),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
