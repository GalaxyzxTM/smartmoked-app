import 'package:flutter/material.dart';

import '../models/session.dart';
import '../services/api_service.dart';
import '../theme.dart';
import '../utils/format.dart';
import '../utils/text_limit.dart';
import '../widgets/design.dart';
import 'confirmation_screen.dart';
import 'sign_in_screen.dart';

// The broad groups a resident may choose; the server accepts exactly these.
const List<String> reportGroups = ['Not sure', 'Infrastructure', 'Environment', 'Safety hazard'];

const int maxDescription = 1000;
const int maxAddress = 200;

// A resident writes a report in their own words and sends it once.
class NewReportScreen extends StatefulWidget {
  final Session session;

  const NewReportScreen({super.key, required this.session});

  @override
  State<NewReportScreen> createState() => _NewReportScreenState();
}

class _NewReportScreenState extends State<NewReportScreen> {
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  String _group = reportGroups.first;

  // Kept while the report sent is the same, so a retry is recognised by the
  // server; replaced when the report sent differs, so the change is saved.
  String _requestId = ApiService.newRequestId();
  String? _lastSent; // the report (text, address, group) of the last try

  bool _sending = false;
  String? _error;
  // Discard was chosen while the report was already on its way. It cannot be
  // taken back, so the answer decides: saved -> Confirmation (the truth),
  // not saved -> the screen closes as asked.
  bool _leaveAfterSend = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  bool get _hasText => _descriptionController.text.isNotEmpty || _addressController.text.isNotEmpty;

  // Typing again: the old message goes (and the counter updates).
  void _changed() {
    setState(() => _error = null);
  }

  Future<void> _send() async {
    if (_sending) return; // a second tap, or Enter + tap, does nothing

    final description = _descriptionController.text.trim();
    final address = _addressController.text.trim();
    // Checked before any request; the server checks the same rules again.
    if (codePoints(description) < 10) {
      setState(() => _error = 'Please describe the problem in at least 10 characters');
      return;
    }
    if (codePoints(address) < 5) {
      setState(() => _error = 'Add an address of at least 5 characters');
      return;
    }

    // Compared by content, not by keystrokes: typing a letter and deleting it,
    // or picking the same group again, is still the same report.
    final report = '$description\n$address\n$_group';
    if (report != _lastSent) {
      _requestId = ApiService.newRequestId();
      _lastSent = report;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    // Once this screen is being replaced, Send stays locked: during the slide
    // animation the old button is still on screen and could be tapped again.
    var leaving = false;
    try {
      final ticket = await ApiService.createReport(
        token: widget.session.token,
        description: description,
        address: address,
        group: _group,
        requestId: _requestId,
      );
      if (!mounted) return;
      leaving = true;
      // Confirmation replaces everything above My Reports (the first screen):
      // this screen, and the "Discard?" question if Back was pressed while
      // sending. Done and Back from it then always return to My Reports.
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => ConfirmationScreen(ticket: ticket)),
        (route) => route.isFirst,
      );
    } on SignInExpired {
      if (!mounted) return;
      leaving = true;
      goToSignInExpired(context);
    } on ApiException catch (e) {
      // The form keeps what was typed, ready to try again.
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = ApiService.serverError);
    } finally {
      // Not sent, and the user had chosen Discard: leave now.
      if (mounted && !leaving && _leaveAfterSend) {
        leaving = true;
        Navigator.pop(context);
      }
      if (mounted && !leaving) setState(() => _sending = false);
    }
  }

  // Back with typed text: ask first, so a report is never lost by mistake.
  Future<void> _confirmLeave() async {
    // Discard is already chosen and the screen leaves when the answer comes:
    // no second question (its dialog would be what gets closed instead).
    if (_leaveAfterSend) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.dangerBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
        ),
        title: const Text('Discard this report?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep writing'),
          ),
          // Red, so the step that loses the text stands out.
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFD92D20),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    if (_sending) {
      _leaveAfterSend = true; // _send() leaves when the answer arrives
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // PopScope: with text typed, Back is held and the question is asked instead.
    return PopScope(
      canPop: !_hasText,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: brandAppBar(title: const Text('New Report')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // First on the screen, with an icon, so it is seen before writing.
              const EmergencyCard('Not for emergencies – if anyone is at risk, call emergency services'),
              const SizedBox(height: 16),
              // The fields take their filled, rounded look from the app theme.
              TextField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'What is the problem?',
                  alignLabelWithHint: true,
                  helperText: 'Please do not write names or phone numbers',
                  // With large text the hint wraps instead of being cut off.
                  helperMaxLines: 10,
                  counterText: '${codePoints(_descriptionController.text)}/$maxDescription',
                ),
                readOnly: _sending, // what is being sent cannot change mid-way
                textDirection: directionOf(_descriptionController.text),
                minLines: 3,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                inputFormatters: [CodePointLimit(maxDescription)],
                onChanged: (_) => _changed(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
                readOnly: _sending,
                textDirection: directionOf(_addressController.text),
                // Done only closes the keyboard: the group below may still be
                // chosen, so sending is left to the Send button.
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.fullStreetAddress],
                inputFormatters: [CodePointLimit(maxAddress)],
                onChanged: (_) => _changed(),
              ),
              const SizedBox(height: 16),
              const SectionLabel('Group'),
              const SizedBox(height: 8),
              _GroupPicker(
                selected: _group,
                // While sending, the group cannot change (like the fields).
                onSelected: _sending
                    ? null
                    : (group) {
                        _group = group;
                        _changed();
                      },
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                MessageBox(_error!),
                const SizedBox(height: 16),
              ],
              BrandButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    // The label tells screen-reader users what is happening.
                    ? const ButtonSpinner('Sending')
                    : const Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.send_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Send'),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// The four groups as tiles, one of them chosen. Two per row; one per row with
// large text, so every name has room. onSelected null = locked (while sending).
class _GroupPicker extends StatelessWidget {
  final String selected;
  final ValueChanged<String>? onSelected;

  const _GroupPicker({required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final perRow = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1 : 2;
    final rows = <Widget>[];
    for (var i = 0; i < reportGroups.length; i += perRow) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      final groups = reportGroups.skip(i).take(perRow).toList();
      rows.add(
        // Tiles side by side share the height of the taller one.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < groups.length; j++) ...[
                if (j > 0) const SizedBox(width: 10),
                Expanded(
                  child: _GroupTile(
                    group: groups[j],
                    selected: groups[j] == selected,
                    onTap: onSelected == null ? null : () => onSelected!(groups[j]),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

// One group: its icon on its colour, then its name. The chosen one takes the
// group's colour for its border and background, and shows a check.
class _GroupTile extends StatelessWidget {
  final String group;
  final bool selected;
  final VoidCallback? onTap;

  const _GroupTile({required this.group, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = groupStyle(group);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: selected ? style.color : AppColors.fieldBorder, width: 1.5),
    );
    // Read out as a choice among four: "Infrastructure, selected".
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? style.background : Colors.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    // White on the chosen tile, so it still stands out there.
                    color: selected ? Colors.white : style.background,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(style.icon, size: 19, color: style.color),
                ),
                const SizedBox(width: 10),
                Flexible(
                  fit: FlexFit.tight,
                  child: Text(
                    group,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.ink),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(color: style.color, shape: BoxShape.circle),
                    child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
