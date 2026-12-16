import 'dart:math';

/// The server's password rule (`WEAK_PASSWORD`): 8–72 characters with a letter
/// and a number. Checked here too so the form says so before a round trip.
String? validateTeamPassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Enter a password, or tap Generate';
  if (v.length < 8) return 'Use at least 8 characters';
  if (v.length > 72) return 'Use at most 72 characters';
  if (!RegExp('[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
    return 'Include a letter and a number';
  }
  return null;
}

String? validateTeamEmail(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter their email address';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(v)) {
    return 'Enter a valid email address';
  }
  return null;
}

String? validateTeamName(String? value) =>
    (value ?? '').trim().isEmpty ? 'Enter their name' : null;

/// 10 characters from an alphabet with no look-alikes (no 0/O, 1/l/I), always
/// with at least one letter and one digit — easy to read out over the phone.
String generateTeamPassword({Random? random}) {
  final rng = random ?? Random.secure();
  const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz';
  const digits = '23456789';
  const all = letters + digits;
  final chars = <String>[
    letters[rng.nextInt(letters.length)],
    digits[rng.nextInt(digits.length)],
    for (var i = 0; i < 8; i++) all[rng.nextInt(all.length)],
  ]..shuffle(rng);
  return chars.join();
}
