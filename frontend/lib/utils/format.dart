import 'package:flutter/widgets.dart';

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _two(int n) => n.toString().padLeft(2, '0');

// "12 Dec 2026, 15:59" in the phone's time zone (the server stores UTC).
String formatTime(DateTime time) {
  final local = time.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}, ${formatClock(local)}';
}

// "15:59" in the phone's time zone.
String formatClock(DateTime time) {
  final local = time.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

// Hebrew (or Arabic) text is written right to left: a text follows its first
// letter, so punctuation and alignment look right.
TextDirection directionOf(String text) {
  final firstLetter = RegExp(r'[A-Za-z֐-ۿ]').firstMatch(text)?.group(0);
  if (firstLetter != null && RegExp(r'[֐-ۿ]').hasMatch(firstLetter)) {
    return TextDirection.rtl;
  }
  return TextDirection.ltr;
}
