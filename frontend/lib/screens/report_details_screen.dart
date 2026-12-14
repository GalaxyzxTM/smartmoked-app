import 'package:flutter/material.dart';

import '../models/report.dart';
import '../models/session.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../widgets/design.dart';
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
      // scaleDown: with very large text the ticket shrinks instead of being cut.
      appBar: brandAppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(widget.ticket),
        ),
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_notFound) {
      // Trying again cannot help here, so only Back is offered.
      return _centered([
        const Icon(Icons.search_off_rounded, size: 44, color: AppColors.inkFaint),
        const SizedBox(height: 14),
        MessageBox(ApiService.reportNotFound),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Back')),
      ]);
    }
    if (_error != null) {
      return _centered([
        const Icon(Icons.cloud_off_rounded, size: 44, color: AppColors.inkFaint),
        const SizedBox(height: 14),
        MessageBox(_error!),
        const SizedBox(height: 16),
        FilledButton(onPressed: _loading ? null : _load, child: const Text('Try again')),
      ]);
    }
    final report = _report;
    if (report == null) {
      return const Center(child: CircularProgressIndicator(semanticsLabel: 'Loading the report'));
    }

    const notAssigned = 'Not assigned yet';
    final group = groupStyle(report.group);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1) Where the report stands. The tracker writes each status word
          // once, so the current status is never shown twice.
          _SectionCard(children: [
            const SectionLabel('Status'),
            const SizedBox(height: 12),
            StatusTracker(report.status),
            const SizedBox(height: 16),
            _InfoRow(Icons.send_rounded, 'Sent', formatTime(report.createdAt)),
            const _RowDivider(),
            _InfoRow(Icons.schedule_rounded, 'Last change', formatTime(report.updatedAt)),
          ]),
          const SizedBox(height: 11),
          // 2) The resident's own words, with a quote line at their start.
          _SectionCard(children: [
            const SectionLabel('What you wrote'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(left: 10),
              decoration: const BoxDecoration(
                border: Border(left: BorderSide(color: Color(0xFFC9D1E3), width: 3)),
              ),
              child: Text(
                report.description,
                textDirection: directionOf(report.description),
                style: const TextStyle(fontSize: 14.5, height: 1.45, color: AppColors.body),
              ),
            ),
          ]),
          const SizedBox(height: 11),
          // 3) Where it is and who handles it; unset values say so.
          _SectionCard(children: [
            _InfoRow(Icons.place_outlined, 'Address', report.address),
            const _RowDivider(),
            _InfoRow(group.icon, 'Group', report.group,
                iconColor: group.color, iconBackground: group.background),
            const _RowDivider(),
            _InfoRow(Icons.sell_outlined, 'Category', report.category ?? notAssigned,
                muted: report.category == null),
            const _RowDivider(),
            _InfoRow(Icons.apartment_rounded, 'Department', report.department ?? notAssigned,
                muted: report.department == null),
          ]),
          const SizedBox(height: 11),
          // 4) What staff wrote back, as chat bubbles, oldest first.
          _SectionCard(children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1EEFF),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.forum_outlined, size: 18, color: Color(0xFF5B47D6)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Notes from staff',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (report.notes.isEmpty)
              const Text('No notes from staff yet', style: TextStyle(color: AppColors.inkSoft)),
            for (final note in report.notes) _NoteBubble(note),
          ]),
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

// A white card with the screen's inner padding.
class _SectionCard extends StatelessWidget {
  final List<Widget> children;

  const _SectionCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}

// The thin line between two info rows.
class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 19, thickness: 1, color: Color(0xFFEEF1F7));
  }
}

// An icon tile, then the label with the value under it. The label is always
// above the value, so a word like "Department" has the full width and never
// breaks mid-word, even with very large system text.
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color iconColor;
  final Color iconBackground;
  final bool muted; // an unset value ("Not assigned yet"): faint and italic

  const _InfoRow(
    this.icon,
    this.label,
    this.value, {
    this.iconColor = AppColors.blue,
    this.iconBackground = AppColors.iconTile,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    // MergeSemantics: a screen reader reads "Sent, 12 Dec 13:59" as one item.
    return MergeSemantics(
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: iconBackground, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.inkFaint,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  textDirection: directionOf(value),
                  style: muted
                      ? const TextStyle(fontSize: 14, color: AppColors.inkFaint, fontStyle: FontStyle.italic)
                      : const TextStyle(fontSize: 14, color: AppColors.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// One staff note: a small department avatar, then the text in a violet bubble
// with its time under it.
class _NoteBubble extends StatelessWidget {
  final ReportNote note;

  const _NoteBubble(this.note);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppGradients.button),
            child: const Icon(Icons.apartment_rounded, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
              decoration: const BoxDecoration(
                color: Color(0xFFF1EEFF),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                  bottomLeft: Radius.circular(4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    note.text,
                    textDirection: directionOf(note.text),
                    style: const TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF2E2770)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatTime(note.createdAt),
                    style: const TextStyle(fontSize: 11, color: Color(0xFF7D74B8)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
