import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/design.dart';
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
    final items = _items;
    final count = items?.length ?? 0;
    return Scaffold(
      // The darker violet staff header, so staff never mistake it for the
      // resident app.
      appBar: brandAppBar(
        staff: true,
        toolbarHeight: 96,
        // A staff account without a department shows the plain title, never "null".
        // scaleDown: with very large text the title shrinks instead of hiding
        // the department name.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // A small "Staff" badge above the title.
              Container(
                padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.badge_outlined, size: 13, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      'Staff',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                department == null ? 'Work Queue' : 'Work Queue – $department',
                style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w700, color: Colors.white),
              ),
              if (items != null && items.isNotEmpty)
                Text(
                  '$count ${count == 1 ? 'report' : 'reports'} · oldest first',
                  style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.8)),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            color: Colors.white,
            style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.15)),
            onPressed: _load,
          ),
          const SizedBox(width: 8),
          TextButton(
            style: headerButtonStyle(),
            onPressed: () => signOut(context, widget.session),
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
        // A thin bar while a queue is shown and a refresh runs; its space is
        // always kept, so the list never jumps.
        bottom: items != null
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: _loading
                    ? const LinearProgressIndicator(color: Colors.white, backgroundColor: Colors.white24)
                    : const SizedBox(height: 4),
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
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 60, 10, 0),
            child: EmptyState(
              icon: Icons.task_alt_rounded,
              title: 'No reports in your queue',
              subtitle: 'New reports for your department will show up here',
            ),
          ),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 11),
          _QueueRow(item: items[i]),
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
    final sent = formatTime(item.createdAt);
    // One unit for the screen reader, read as
    // "ticket, status, sent date, group, address, text".
    return Semantics(
      container: true,
      label: '${item.ticket}, ${item.status}, sent $sent, ${item.group}, ${item.address}, '
          '${item.description}',
      excludeSemantics: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        // The coloured strip on the left tells the group at a glance; the
        // group is also written in its chip, never colour alone.
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: groupStyle(item.group).color, width: 5)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 15, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Wrap: with very large text the status moves to the next line.
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        item.ticket,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      // The status is always a word, never a colour alone.
                      StatusPill(item.status),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    GroupChip(item.group),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.schedule_rounded, size: 14, color: AppColors.inkSoft),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Sent: $sent',
                            style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                // The address on its own line, in its own direction: a long Hebrew
                // address is cut at its own end ("…" on its left), never at its start.
                Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 14, color: AppColors.inkSoft),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        item.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: directionOf(item.address),
                        style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                // What the resident wrote, on a soft panel, cut after three lines.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F8FC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    item.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: directionOf(item.description),
                    style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.body),
                  ),
                ),
                const SizedBox(height: 9),
                // Staff never see who sent a report.
                const Row(
                  children: [
                    Icon(Icons.visibility_off_outlined, size: 13, color: AppColors.inkFaint),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Sender hidden',
                        style: TextStyle(fontSize: 11.5, color: AppColors.inkFaint),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
