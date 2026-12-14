import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/design.dart';

// Shown after a report was saved: the ticket number is the resident's proof.
// It replaced New Report, so Done and Back both return to My Reports and the
// report can never be sent again from here.
class ConfirmationScreen extends StatelessWidget {
  final String ticket;

  const ConfirmationScreen({super.key, required this.ticket});

  @override
  Widget build(BuildContext context) {
    // A soft green glow at the top, fading into the usual background.
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.successBg, AppColors.background],
          stops: [0, 0.45],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Report sent'),
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.ink,
          titleTextStyle: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: AppColors.ink),
        ),
        body: Center(
          // Scrolls on a small screen or in landscape instead of overflowing.
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              // On a tablet the content stays a readable width.
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: _SuccessEmblem()),
                  const SizedBox(height: 20),
                  _TicketCard(ticket: ticket),
                  const SizedBox(height: 16),
                  // The urgency is not assessed yet, so the warning is always shown.
                  const EmergencyCard('If anyone is at risk, call emergency services now'),
                ],
              ),
            ),
          ),
        ),
        // Done is pinned at the bottom: always in reach, even when the
        // content above has to scroll (small phone, landscape, large text).
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SizedBox(
                width: double.infinity,
                child: BrandButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Three teal circles, one inside the other, with a white check in the middle.
class _SuccessEmblem extends StatelessWidget {
  const _SuccessEmblem();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      height: 132,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.teal.withValues(alpha: 0.10),
      ),
      child: Container(
        width: 100,
        height: 100,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.teal.withValues(alpha: 0.18),
        ),
        child: Container(
          width: 70,
          height: 70,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF16B8A6), Color(0xFF0E8F8A)],
            ),
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 36),
        ),
      ),
    );
  }
}

// The ticket stub: the number, a torn-off dashed line, the team and the status.
class _TicketCard extends StatelessWidget {
  final String ticket;

  const _TicketCard({required this.ticket});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'YOUR TICKET',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
                color: AppColors.inkFaint,
              ),
            ),
            const SizedBox(height: 6),
            // The number in the header gradient; scaled down rather than cut
            // when the text is very large.
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) => AppGradients.header.createShader(bounds),
                  child: Text(
                    ticket,
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(height: 2, child: CustomPaint(painter: _DashedLinePainter())),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.alt_route_rounded, size: 18, color: AppColors.success),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Sent to the triage team',
                    style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            // A new report always starts In triage (the server sets it).
            const StatusTracker('In triage'),
          ],
        ),
      ),
    );
  }
}

// A thin grey dashed line across the card, like the perforation on a ticket.
class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.fieldBorder
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const dash = 6.0;
    const gap = 5.0;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = x + dash < size.width ? x + dash : size.width;
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => false;
}
