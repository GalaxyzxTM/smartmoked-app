import 'package:flutter/material.dart';

import '../theme.dart';

// The shared parts of the app's look: status pill and tracker, group chip,
// gradient header, main button, message boxes and the empty state.
// Every status keeps its word next to its colour and icon (never colour alone).

// ---- Status -------------------------------------------------------------

class StatusStyle {
  final IconData icon;
  final Color color; // icon and text
  final Color background;

  const StatusStyle(this.icon, this.color, this.background);
}

// The three statuses, in the order a report moves through them.
const List<String> statusSteps = ['In triage', 'Routed', 'In progress'];

StatusStyle statusStyle(String status) {
  switch (status) {
    case 'In triage':
      return const StatusStyle(Icons.hourglass_top_rounded, Color(0xFF8A5300), Color(0xFFFFF2D9));
    case 'Routed':
      return const StatusStyle(Icons.alt_route_rounded, Color(0xFF4338CA), Color(0xFFECEAFF));
    case 'In progress':
      return const StatusStyle(Icons.autorenew_rounded, Color(0xFF0A6F5E), Color(0xFFDAF5EF));
    default: // a status this app version does not know yet: still shown as a word
      return const StatusStyle(Icons.info_outline_rounded, AppColors.inkSoft, AppColors.iconTile);
  }
}

// "In triage" with its icon, on its colour.
class StatusPill extends StatelessWidget {
  final String status;

  const StatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = statusStyle(status);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
      decoration: BoxDecoration(color: style.background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 14, color: style.color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              status,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: style.color),
            ),
          ),
        ],
      ),
    );
  }
}

// A square tile with the status icon, at the start of a list row.
class StatusTile extends StatelessWidget {
  final String status;

  const StatusTile(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = statusStyle(status);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: style.background, borderRadius: BorderRadius.circular(14)),
      child: Icon(style.icon, color: style.color, size: 22),
    );
  }
}

// The three steps with the current one lit: In triage -> Routed -> In progress.
// Each step's word appears once, so the current status is always written out.
// A status outside the three is shown as a pill instead.
class StatusTracker extends StatelessWidget {
  final String status;

  const StatusTracker(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final current = statusSteps.indexOf(status);
    if (current < 0) return Align(alignment: Alignment.centerLeft, child: StatusPill(status));
    return Semantics(
      label: 'Status: $status, step ${current + 1} of ${statusSteps.length}',
      excludeSemantics: true,
      child: Stack(
        children: [
          // The line behind the dots, filled up to the current step.
          Positioned(
            top: 15,
            left: 0,
            right: 0,
            child: Row(
              children: [
                const Spacer(),
                Expanded(
                  flex: 4,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6EAF3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: current / (statusSteps.length - 1),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: AppGradients.button,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < statusSteps.length; i++)
                Expanded(child: _TrackerStep(step: statusSteps[i], reached: i <= current, isCurrent: i == current)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackerStep extends StatelessWidget {
  final String step;
  final bool reached;
  final bool isCurrent;

  const _TrackerStep({required this.step, required this.reached, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    final icon = statusStyle(step).icon;
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: reached ? AppGradients.button : null,
            color: reached ? null : Colors.white,
            border: reached ? null : Border.all(color: const Color(0xFFDCE2EE), width: 2),
            boxShadow: isCurrent
                ? [BoxShadow(color: AppColors.blue.withValues(alpha: 0.16), spreadRadius: 5)]
                : null,
          ),
          child: Icon(icon, size: 17, color: reached ? Colors.white : const Color(0xFFB7C0D3)),
        ),
        const SizedBox(height: 6),
        Text(
          step,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: reached ? AppColors.ink : AppColors.inkFaint,
          ),
        ),
      ],
    );
  }
}

// ---- Groups -------------------------------------------------------------

class GroupStyle {
  final IconData icon;
  final Color color;
  final Color background;

  const GroupStyle(this.icon, this.color, this.background);
}

GroupStyle groupStyle(String group) {
  switch (group) {
    case 'Infrastructure':
      return const GroupStyle(Icons.construction_rounded, Color(0xFFC2410C), Color(0xFFFFEDE1));
    case 'Environment':
      return const GroupStyle(Icons.eco_rounded, Color(0xFF15803D), Color(0xFFE2F6E9));
    case 'Safety hazard':
      return const GroupStyle(Icons.health_and_safety_rounded, Color(0xFFB91C1C), Color(0xFFFDE6E6));
    default: // 'Not sure', or a group this version does not know
      return const GroupStyle(Icons.help_outline_rounded, Color(0xFF4B5574), Color(0xFFECEFF6));
  }
}

// "Infrastructure" with its icon, on its colour.
class GroupChip extends StatelessWidget {
  final String group;

  const GroupChip(this.group, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = groupStyle(group);
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
      decoration: BoxDecoration(color: style.background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 14, color: style.color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              group,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: style.color),
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Header -------------------------------------------------------------

// The gradient app bar with rounded bottom corners and two soft rings.
// staff: true gives the darker violet staff header.
AppBar brandAppBar({
  required Widget title,
  List<Widget>? actions,
  PreferredSizeWidget? bottom,
  bool staff = false,
  double? toolbarHeight,
}) {
  return AppBar(
    title: title,
    actions: actions,
    bottom: bottom,
    toolbarHeight: toolbarHeight,
    titleSpacing: actions == null ? null : 20,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
    ),
    clipBehavior: Clip.antiAlias,
    flexibleSpace: _HeaderBackground(staff: staff),
  );
}

class _HeaderBackground extends StatelessWidget {
  final bool staff;

  const _HeaderBackground({required this.staff});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: staff ? AppGradients.staffHeader : AppGradients.header),
      child: const Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(right: -90, top: -120, child: HeaderRing(size: 260)),
          Positioned(right: -40, top: -70, child: HeaderRing(size: 160)),
        ],
      ),
    );
  }
}

// A thin see-through circle: the "pulse" rings on the headers.
class HeaderRing extends StatelessWidget {
  final double size;

  const HeaderRing({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.11), width: 1.5),
      ),
    );
  }
}

// Style for the white icon and text buttons on a gradient header.
ButtonStyle headerButtonStyle() => TextButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );

// ---- Buttons and boxes ----------------------------------------------------

// The main action of a screen: a FilledButton on the brand gradient.
// onPressed null = disabled: the gradient turns grey.
class BrandButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;

  const BrandButton({super.key, required this.onPressed, required this.child});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled ? AppGradients.button : null,
        color: enabled ? null : const Color(0xFFC9D1E3),
        borderRadius: BorderRadius.circular(16),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.55),
                  blurRadius: 22,
                  offset: const Offset(0, 12),
                  spreadRadius: -10,
                ),
              ]
            : null,
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          shadowColor: Colors.transparent,
        ),
        child: child,
      ),
    );
  }
}

// A small white spinner for inside a BrandButton while it waits.
class ButtonSpinner extends StatelessWidget {
  final String label; // read out by screen readers

  const ButtonSpinner(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      width: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white, semanticsLabel: label),
    );
  }
}

// The red emergency card: an icon on a strong red square, then the text.
class EmergencyCard extends StatelessWidget {
  final String text;

  const EmergencyCard(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.dangerBorder, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.dangerStrong,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.dangerText,
                fontWeight: FontWeight.w600,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// A message after a failed action, in a soft red box; read out when it appears.
class MessageBox extends StatelessWidget {
  final String text;

  const MessageBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.danger),
          const SizedBox(width: 8),
          Expanded(
            // liveRegion: screen readers read the message out when it appears.
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// An empty list: an icon on a soft tile, a title and one line under it.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyState({super.key, required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE6ECFF), Color(0xFFDDF6F3)],
            ),
          ),
          child: Icon(icon, size: 36, color: AppColors.blue),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: AppColors.inkSoft),
        ),
      ],
    );
  }
}

// A small grey label above a card's content ("What you wrote").
class SectionLabel extends StatelessWidget {
  final String text;

  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.inkSoft),
    );
  }
}
