import 'package:flutter/services.dart';

// Counts characters the way the server does (Unicode code points), so "1000"
// means the same on both sides. Dart's .length would count some emoji twice.
int codePoints(String text) => text.runes.length;

// Stops a field at `max` code points. Only the new part of an edit is cut to
// the room left, so text already in the field is never lost - whether the new
// part was typed, pasted, or a keyboard suggestion replacing a word.
class CodePointLimit extends TextInputFormatter {
  final int max;
  CodePointLimit(this.max);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (codePoints(newValue.text) <= max) return newValue;

    // Work in code points, so an emoji is never split in half.
    final old = oldValue.text.runes.toList();
    final text = newValue.text.runes.toList();
    // The edit is what lies between the unchanged start and the unchanged end.
    var start = 0;
    while (start < old.length && start < text.length && old[start] == text[start]) {
      start++;
    }
    var end = 0;
    while (end < old.length - start &&
        end < text.length - start &&
        old[old.length - 1 - end] == text[text.length - 1 - end]) {
      end++;
    }
    final before = text.sublist(0, start); // unchanged
    final after = text.sublist(text.length - end); // unchanged
    final inserted = text.sublist(start, text.length - end);
    final room = max - before.length - after.length;
    if (room <= 0) return oldValue; // full: the new characters are refused
    final kept = String.fromCharCodes(before + inserted.take(room).toList());
    return TextEditingValue(
      text: kept + String.fromCharCodes(after),
      selection: TextSelection.collapsed(offset: kept.length),
    );
  }
}
