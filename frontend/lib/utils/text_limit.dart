import 'package:flutter/services.dart';

// Counts characters the way the server does (Unicode code points), so "1000"
// means the same on both sides. Dart's .length would count some emoji twice.
int codePoints(String text) => text.runes.length;

// Stops a field at `max` code points. Only the newly typed or pasted part is
// cut to the room left, so text already in the field is never lost.
class CodePointLimit extends TextInputFormatter {
  final int max;
  CodePointLimit(this.max);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (codePoints(newValue.text) <= max) return newValue;

    final old = oldValue.text;
    final selection = oldValue.selection.isValid
        ? oldValue.selection
        : TextSelection.collapsed(offset: old.length);
    final before = old.substring(0, selection.start); // kept as it is
    final after = old.substring(selection.end); // kept as it is
    final text = newValue.text;
    final isInsert = text.length >= before.length + after.length &&
        text.startsWith(before) &&
        text.endsWith(after);
    if (isInsert) {
      final inserted = text.substring(before.length, text.length - after.length);
      final room = max - codePoints(before) - codePoints(after);
      if (room <= 0) return oldValue; // full: the new characters are refused
      final cut = String.fromCharCodes(inserted.runes.take(room));
      return TextEditingValue(
        text: before + cut + after,
        selection: TextSelection.collapsed(offset: before.length + cut.length),
      );
    }
    // Any other change (the whole text replaced): keep its first `max`.
    final cut = String.fromCharCodes(text.runes.take(max));
    return TextEditingValue(text: cut, selection: TextSelection.collapsed(offset: cut.length));
  }
}
