import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';

// Small rules shared by the two forms an ISBN look-up fills (My Store and My
// Publishing), so a scan behaves the same in both.

/// The form's category whose name appears in one of the source's subjects, if
/// any. Subjects are free text ("Fiction / Classics"), so this matches a whole
/// category name inside them, case-insensitively, and otherwise returns null
/// so the dropdown is left for the user.
BookCategory? matchCategory(
  List<BookCategory> options,
  List<String> subjects,
) {
  final haystack = subjects.map((s) => s.toLowerCase()).toList();
  for (final category in options) {
    final name = category.name.toLowerCase().trim();
    if (name.length < 3) continue;
    if (haystack.any((s) => s.contains(name))) return category;
  }
  return null;
}

/// A short description made from a long one: its opening, cut at the end of a
/// sentence when one falls in a sensible place, else at a word, with an
/// ellipsis. Short enough for the API's 1000 character cap with room to spare.
String shortDescriptionFrom(String description, {int max = 250}) {
  final text = description.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.length <= max) return text;

  final window = text.substring(0, max);
  final sentenceEnd = RegExp(r'[.!?](?=\s|$)').allMatches(window).toList();
  if (sentenceEnd.isNotEmpty && sentenceEnd.last.end >= max ~/ 2) {
    return window.substring(0, sentenceEnd.last.end);
  }
  final space = window.lastIndexOf(' ');
  return '${window.substring(0, space > 0 ? space : max).trimRight()}…';
}
