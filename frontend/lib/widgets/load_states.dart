import 'package:flutter/material.dart';

import '../utils/format.dart';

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
        // liveRegion: a screen reader reads the message when it appears.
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
    final colors = Theme.of(context).colorScheme;
    // Pinned above the list: at the largest text on a small or rotated phone
    // it takes at most 40% of the screen and scrolls inside itself, so the
    // list always keeps room.
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
      // primary: false - the list below stays the screen's main scroll view.
      child: SingleChildScrollView(primary: false, child: _content(colors)),
    );
  }

  Widget _content(ColorScheme colors) {
    return Container(
      color: colors.errorContainer,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                'Could not refresh – showing $what as of ${_asOf(loadedAt)}',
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
