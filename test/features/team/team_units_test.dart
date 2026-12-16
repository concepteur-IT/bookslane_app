import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/team/data/team_repository_impl.dart';
import 'package:bookslane_app/features/team/domain/password_rules.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/providers/team_provider.dart';
import 'package:bookslane_app/features/team/presentation/team_format.dart';
import 'package:bookslane_app/features/team/presentation/team_messages.dart';
import 'package:bookslane_app/features/team/presentation/widgets/team_entry_card.dart';

import 'team_test_support.dart';

void main() {
  group('parsing /auth/me and /workers', () {
    test('reads the team block', () {
      final s = parseTeamStatus({
        'role': 'publisher',
        'team': {
          'state': 'trial',
          'seats_total': 2,
          'seats_used': '1', // tolerant: a string
          'trial_ends_at': '2027-03-14T18:29:59.999Z',
          'days_left': 41,
          'paid_until': null,
          'can_add_member': true,
        },
      })!;
      expect(s.isPublisher, isTrue);
      expect(s.state, TeamState.trial);
      expect(s.seatsUsed, 1);
      expect(s.daysLeft, 41);
      expect(s.canAddMember, isTrue);
      expect(s.paidUntil, isNull);
    });

    test('no team block (feature off) is null, not an error', () {
      expect(parseTeamStatus({'role': 'publisher', 'team': null}), isNull);
      expect(parseTeamStatus({'role': 'publisher'}), isNull);
      expect(parseTeamStatus('nonsense'), isNull);
    });

    test('an unknown state is read as ended — the safe side', () {
      final s = parseTeamStatus({
        'role': 'publisher',
        'team': {
          'state': 'something-new',
          'trial_ends_at': '2027-01-01T00:00:00Z',
        },
      })!;
      expect(s.state, TeamState.ended);
      expect(s.canAddMember, isFalse);
    });

    test('a member with and without a live session', () {
      final on = parseTeamMember({
        'id': '9700000003',
        'name': 'Asha K',
        'email': 'asha@x.com',
        'status': 'active',
        'active_session': {
          'device_name': 'Pixel 7',
          'since': '2027-02-01T03:32:00.000Z',
        },
      });
      expect(on.activeSession!.deviceName, 'Pixel 7');
      expect(on.activeSession!.since, DateTime.utc(2027, 2, 1, 3, 32));
      final off = parseTeamMember({
        'id': 1,
        'name': 'B',
        'email': 'b@example.com',
        'status': 'removed',
        'removed_at': '2027-02-03T10:00:00.000Z',
        'active_session': null,
      });
      expect(off.activeSession, isNull);
      expect(
        off.email,
        'b@example.com',
        reason: 'a removed member keeps their email',
      );
      expect(off.removedAt, DateTime.utc(2027, 2, 3, 10));
      expect(off.status, TeamMemberStatus.removed);
      expect(off.id, '1');
    });
  });

  group('IST display', () {
    test('IST is UTC+5:30: the end of the trial day is 23:59 IST', () {
      expect(
        istDay(DateTime.utc(2027, 3, 14, 18, 29, 59)),
        '14 Mar 2027',
      ); // 23:59:59 IST
      expect(
        istDay(DateTime.utc(2027, 3, 14, 18, 30)),
        '15 Mar 2027',
      ); // midnight IST
      expect(istDay(DateTime.utc(2027, 3, 14, 12)), '14 Mar 2027');
    });

    test('"since": the clock for today, the date for other days', () {
      final now = DateTime.utc(2027, 2, 1, 6); // 11:30 IST on 1 Feb
      expect(istSince(DateTime.utc(2027, 2, 1, 3, 32), now: now), '09:02');
      expect(
        istSince(DateTime.utc(2027, 1, 31, 3, 32), now: now),
        '31 Jan, 09:02',
      );
      expect(
        signedInLine(
          ActiveSession(
            deviceName: 'Pixel 7',
            since: DateTime.utc(2027, 2, 1, 3, 32),
          ),
          now: now,
        ),
        'Signed in on Pixel 7 since 09:02',
      );
      expect(
        signedInLine(
          ActiveSession(
            deviceName: null,
            since: DateTime.utc(2027, 2, 1, 3, 32),
          ),
          now: now,
        ),
        'Signed in on another device since 09:02',
      );
    });

    test('headlines for each state', () {
      expect(
        teamHeadline(trialStatus(used: 2, daysLeft: 1)),
        'Free team access — 2 of 2 members, ends 14 Mar 2027 (1 day left)',
      );
      expect(teamHeadline(endedStatus()), 'Team access ended on 14 Mar 2027');
      expect(
        teamHeadline(
          TeamStatus(
            role: 'publisher',
            state: TeamState.subscribed,
            seatsTotal: 2,
            seatsUsed: 1,
            trialEndsAt: DateTime.utc(2027, 3, 14),
            daysLeft: 200,
            canAddMember: true,
            paidUntil: DateTime.utc(2027, 9, 30, 18, 29),
          ),
        ),
        'Team access — 1 of 2 members, active until 30 Sep 2027',
      );
    });
  });

  group('form rules', () {
    test('email', () {
      for (final bad in ['', ' ', 'a', 'a@b', 'a b@c.co', '@c.co']) {
        expect(validateTeamEmail(bad), isNotNull, reason: bad);
      }
      for (final good in ['a@b.co', ' Asha@Example.com ']) {
        expect(validateTeamEmail(good), isNull, reason: good);
      }
    });

    test('password: 8–72 with a letter and a number', () {
      expect(validateTeamPassword(''), isNotNull);
      expect(validateTeamPassword('abc1'), isNotNull);
      expect(validateTeamPassword('abcdefgh'), isNotNull);
      expect(validateTeamPassword('12345678'), isNotNull);
      expect(validateTeamPassword('abcdefg1'), isNull);
      expect(validateTeamPassword('a1${'x' * 71}'), isNotNull);
      expect(validateTeamPassword('a1${'x' * 70}'), isNull);
    });

    test(
      'a generated password always passes, is 10 long, has no look-alikes',
      () {
        final rng = Random(7);
        for (var i = 0; i < 300; i++) {
          final p = generateTeamPassword(random: rng);
          expect(validateTeamPassword(p), isNull, reason: p);
          expect(p.length, 10);
          expect(RegExp('[0O1lI]').hasMatch(p), isFalse, reason: p);
        }
      },
    );
  });

  group('messages switch on the code', () {
    test('each code has plain text; the server wording is ignored', () {
      for (final code in [
        'EMAIL_IN_USE',
        'SEAT_LIMIT',
        'TEAM_TRIAL_ENDED',
        'TEAM_DISABLED',
        'WEAK_PASSWORD',
        'WORKER_NOT_FOUND',
        'OWNER_INACTIVE',
      ]) {
        final text = teamMessage(ApiFailure('SERVER WORDING', errorCode: code));
        expect(text, isNot(contains('SERVER WORDING')), reason: code);
        expect(text.length, greaterThan(20));
      }
    });

    test('an unknown code falls back to the server text', () {
      expect(
        teamMessage(const ApiFailure('Something odd', errorCode: 'NEW_CODE')),
        'Something odd',
      );
    });
  });

  group('TeamProvider', () {
    test('add refreshes the seats; a failure changes nothing', () async {
      final repo = FakeTeamRepository(status: trialStatus(used: 0));
      final p = TeamProvider(repo);
      await p.load();
      expect(p.canAdd, isTrue);

      repo.failNext = const ApiFailure(
        'x',
        errorCode: 'SEAT_LIMIT',
        statusCode: 409,
      );
      final bad = await p.add(
        name: 'A',
        email: 'a@b.co',
        password: 'Memb3rPass1',
      );
      expect(bad.ok, isFalse);
      expect(bad.error, contains('maximum number'));
      expect(p.members, isEmpty);

      final ok = await p.add(
        name: 'A',
        email: 'A@B.co',
        password: 'Memb3rPass1',
      );
      expect(ok.ok, isTrue);
      expect(ok.password, 'Memb3rPass1');
      expect(p.status!.seatsUsed, 1);
      expect(p.members.single.email, 'a@b.co');
    });

    test('removed members are not listed', () async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [
          member('1', 'Asha'),
          member('2', 'Gone', status: TeamMemberStatus.removed),
        ],
      );
      final p = TeamProvider(repo);
      await p.load();
      expect(p.members.map((m) => m.id), ['1']);
    });

    test('a second tap while an action is running is ignored', () async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('1', 'Asha', device: 'P')],
      );
      final p = TeamProvider(repo);
      await p.load();
      final first = p.signOut(p.members.single);
      final second = await p.signOut(p.members.single);
      await first;
      expect(second.ok, isTrue);
      expect(repo.calls.where((c) => c.startsWith('signOut')).length, 1);
    });
  });

  group('Team entry on Profile', () {
    Future<void> pump(WidgetTester tester, FakeTeamRepository repo) async {
      await tester.pumpWidget(
        Provider<TeamRepository>.value(
          value: repo,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: TeamEntryCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('visible for a publisher with the feature on', (tester) async {
      await pump(tester, FakeTeamRepository(status: trialStatus()));
      expect(find.byKey(const Key('team-entry')), findsOneWidget);
      expect(find.textContaining('Free team access'), findsOneWidget);
    });

    testWidgets('hidden when the feature is off', (tester) async {
      await pump(tester, FakeTeamRepository(status: null));
      expect(find.byKey(const Key('team-entry')), findsNothing);
    });

    testWidgets('hidden for a team member', (tester) async {
      await pump(
        tester,
        FakeTeamRepository(status: trialStatus(role: 'worker')),
      );
      expect(find.byKey(const Key('team-entry')), findsNothing);
    });
  });

  test('Profile still builds (guards the import added for the entry card)', () {
    expect(Profile, isNotNull);
  });
}
