import 'package:flutter/material.dart';

import '../models/session.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import '../utils/text_limit.dart';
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
        title: const Text('Discard this report?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep writing'),
          ),
          TextButton(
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
    final colors = Theme.of(context).colorScheme;
    // PopScope: with text typed, Back is held and the question is asked instead.
    return PopScope(
      canPop: !_hasText,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('New Report')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // First on the screen, with an icon, so it is seen before writing.
              Card(
                color: colors.errorContainer,
                child: ListTile(
                  leading: Icon(Icons.warning_amber, color: colors.onErrorContainer),
                  title: Text(
                    'Not for emergencies – if anyone is at risk, call emergency services',
                    style: TextStyle(color: colors.onErrorContainer),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'What is the problem?',
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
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
                  border: OutlineInputBorder(),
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
              DropdownButtonFormField<String>(
                initialValue: _group,
                // Takes the full width, so with very large text the group name
                // fits the field instead of overflowing it.
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Group',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final group in reportGroups)
                    DropdownMenuItem(value: group, child: Text(group)),
                ],
                onChanged: _sending
                    ? null
                    : (value) {
                        _group = value ?? reportGroups.first;
                        _changed();
                      },
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(color: colors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        // The label tells screen-reader users what is happening.
                        child: CircularProgressIndicator(strokeWidth: 2, semanticsLabel: 'Sending'),
                      )
                    : const Text('Send'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
