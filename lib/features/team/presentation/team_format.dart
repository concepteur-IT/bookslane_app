import 'package:bookslane_app/features/orders/presentation/order_format.dart';
import 'package:bookslane_app/features/team/domain/team.dart';

/// The shop works in India Standard Time, whatever the phone's zone says.
DateTime toIst(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 5, minutes: 30));

/// `14 Mar 2027`, as the date falls in IST.
String istDay(DateTime instant) => formatDay(toIst(instant));

/// `3:30:45 pm`, the exact time in IST, seconds included.
String istClock(DateTime instant) {
  final d = toIst(instant);
  final hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  final second = d.second.toString().padLeft(2, '0');
  return '$hour12:$minute:$second ${d.hour < 12 ? 'am' : 'pm'}';
}

String _clock(DateTime ist) {
  final h = ist.hour.toString().padLeft(2, '0');
  final m = ist.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

/// `09:02` for today (in IST), `1 Feb, 09:02` for any other day.
String istSince(DateTime instant, {DateTime? now}) {
  final at = toIst(instant);
  final today = toIst(now ?? DateTime.now());
  final sameDay =
      at.year == today.year && at.month == today.month && at.day == today.day;
  if (sameDay) return _clock(at);
  final day = formatDay(at).split(' ').take(2).join(' ');
  return '$day, ${_clock(at)}';
}

/// "Signed in on Pixel 7 since 09:02".
String signedInLine(ActiveSession s, {DateTime? now}) {
  final device = s.deviceName ?? 'another device';
  return 'Signed in on $device since ${istSince(s.since, now: now)}';
}

/// The line at the top of the Team screen.
String teamHeadline(TeamStatus s) {
  final members = '${s.seatsUsed} of ${s.seatsTotal} members';
  return switch (s.state) {
    TeamState.trial =>
      'Free team access — $members, ends ${istDay(s.trialEndsAt)} '
          '(${_days(s.daysLeft)} left)',
    TeamState.subscribed =>
      'Team access — $members'
          '${s.paidUntil == null ? '' : ', active until ${istDay(s.paidUntil!)}'}',
    TeamState.ended => 'Team access ended on ${istDay(s.trialEndsAt)}',
  };
}

String _days(int n) => n == 1 ? '1 day' : '$n days';
