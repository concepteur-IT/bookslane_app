// ISBN helpers. The API stores and compares the canonical ISBN-13, so the app
// checks the same way before it ever asks: the same book typed as ISBN-10,
// ISBN-13, with hyphens or with spaces is one book.

/// Spaces and hyphens removed, a trailing `x` upper-cased.
String cleanIsbn(String raw) =>
    raw.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

int _check13(String first12) {
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(first12[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - (sum % 10)) % 10;
}

bool _valid10(String d) {
  if (!RegExp(r'^\d{9}[\dX]$').hasMatch(d)) return false;
  var sum = 0;
  for (var i = 0; i < 10; i++) {
    final value = d[i] == 'X' ? 10 : int.parse(d[i]);
    sum += value * (10 - i);
  }
  return sum % 11 == 0;
}

/// The canonical ISBN-13 for a valid ISBN-10 or ISBN-13, or null when [raw] is
/// not a valid ISBN (wrong length, bad characters or a wrong check digit).
String? toIsbn13(String raw) {
  final d = cleanIsbn(raw);
  if (RegExp(r'^\d{13}$').hasMatch(d) &&
      _check13(d.substring(0, 12)) == int.parse(d[12])) {
    return d;
  }
  if (_valid10(d)) {
    final first12 = '978${d.substring(0, 9)}';
    return '$first12${_check13(first12)}';
  }
  return null;
}
