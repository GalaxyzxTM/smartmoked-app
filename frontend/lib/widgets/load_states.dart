import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/format.dart';
import 'design.dart';

// What a list screen shows when a load fails, shared by My Reports and
// Work Queue so both behave and read the same.

// A message with a Try again button (no list loaded yet).
class LoadMessage extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const LoadMessage({super.key, required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // The cloud with a line through it: "could not reach the server".
        const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.danger),
        const SizedBox(height: 12),
        // liveRegion: a screen reader reads the message when it appears.
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 16),
        // BrandButton is a FilledButton on the brand gradient.
        BrandButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}

// Over a list that could not be refreshed:
// "Could not refresh – showing <what> as of 15:59  [Try again]"
class StaleBanner extends StatelessWidget {
  final String what; // "your reports", "the queue"
  final DateTime loadedAt;
  final VoidCallback onRetry;

  const StaleBanner({super.key, required this.what, required this.loadedAt, required this.onRetry});

  // "15:59" today; the full date otherwise (an app left open overnight).
  static String _asOf(DateTime time) {
    final now = DateTime.now();
    final sameDay = time.year == now.year && time.month == now.month && time.day == now.day;
    return sameDay ? formatClock(time) : formatTime(time);
  }

  @override
  Widget build(BuildContext context) {
    // Pinned above the list: at the largest text on a small or rotated phone
    // it takes at most 40% of the screen and scrolls inside itself, so the
    // list always keeps room.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
      // primary: false - the list below stays the screen's main scroll view.
      child: SingleChildScrollView(primary: false, child: _content()),
    );
  }

  Widget _content() {
    // Amber, not red: the list is still there, only not current.
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warningBorder, width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 20, color: AppColors.warningText),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Could not refresh – showing $what as of ${_asOf(loadedAt)}',
                style: const TextStyle(
                  color: AppColors.warningText,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.warningText,
              backgroundColor: Colors.white,
            ),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
