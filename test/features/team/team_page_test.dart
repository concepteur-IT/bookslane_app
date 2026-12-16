import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/team/domain/team.dart';
import 'package:bookslane_app/features/team/presentation/pages/team_page.dart';

import 'team_test_support.dart';

Future<void> _pump(WidgetTester tester, FakeTeamRepository repo) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    Provider<TeamRepository>.value(
      value: repo,
      child: MaterialApp(theme: AppTheme.light, home: const TeamPage()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('states', () {
    testWidgets('trial with members: header, seats, rows, add enabled', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha', device: 'Pixel 7')],
      );
      await _pump(tester, repo);

      expect(
        find.text(
          'Free team access — 1 of 2 members, ends 14 Mar 2027 (41 days left)',
        ),
        findsOneWidget,
        reason:
            'the end is the last IST day: 18:29 UTC is 23:59 IST: still 14 Mar',
      );
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.byKey(const Key('team-ended-help')), findsNothing);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(
        find.text('ADD MEMBER'),
        findsOneWidget,
        reason: 'Add opens the form',
      );
    });

    testWidgets('a trial with no members yet shows the empty state and Add', (
      tester,
    ) async {
      await _pump(tester, FakeTeamRepository(status: trialStatus(used: 0)));
      expect(find.byKey(const Key('team-empty')), findsOneWidget);
      expect(find.textContaining('Add up to 2 people'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
    });

    testWidgets('both seats used: Add is off and says why', (tester) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 2),
        members: [member('11', 'Asha'), member('12', 'Bala')],
      );
      await _pump(tester, repo);
      expect(find.byKey(const Key('team-full-note')), findsOneWidget);
      await tester.tap(find.text('Add'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(
        find.text('Add team member'),
        findsNothing,
        reason: 'form not opened',
      );
    });

    testWidgets(
      'ended: members greyed, Add disabled, one plain line, no price/link',
      (tester) async {
        final repo = FakeTeamRepository(
          status: endedStatus(used: 2),
          members: [member('11', 'Asha'), member('12', 'Bala')],
        );
        await _pump(tester, repo);

        expect(find.text('Team access ended on 14 Mar 2027'), findsOneWidget);
        expect(
          find.text('Team access ended'),
          findsNWidgets(2),
          reason: 'a pill on each member',
        );
        expect(find.byKey(const Key('team-ended-help')), findsOneWidget);
        await tester.tap(find.text('Add'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.text('Add team member'), findsNothing);

        // R1.1: no money language anywhere on this screen.
        final everyText = tester
            .widgetList<Text>(find.byType(Text))
            .map(
              (t) => (t.data ?? t.textSpan?.toPlainText() ?? '').toLowerCase(),
            )
            .join(' | ');
        for (final word in [
          '₹',
          'price',
          'pay',
          'subscribe',
          'upgrade',
          'buy',
          r'$',
        ]) {
          expect(everyText.contains(word), isFalse, reason: 'found "$word"');
        }
      },
    );

    testWidgets('feature off on the server: a plain message, no crash', (
      tester,
    ) async {
      await _pump(tester, FakeTeamRepository(status: null));
      expect(find.text('Team members are not available yet.'), findsOneWidget);
    });

    testWidgets('a failed load offers TRY AGAIN', (tester) async {
      final repo = FakeTeamRepository(status: trialStatus())
        ..failList = const ApiFailure('Cannot reach the server.');
      await _pump(tester, repo);
      expect(find.text('Cannot reach the server.'), findsOneWidget);
      repo.failList = null;
      await tester.tap(find.text('TRY AGAIN'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-headline')), findsOneWidget);
    });
  });

  group('Log out button', () {
    testWidgets('shows only while signed in, with where and since when (IST)', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 2),
        members: [
          member(
            '11',
            'Asha',
            device: 'Pixel 7',
            since: DateTime.now().toUtc(),
          ),
          member('12', 'Bala'),
        ],
      );
      await _pump(tester, repo);
      expect(find.byKey(const Key('logout-11')), findsOneWidget);
      expect(find.byKey(const Key('logout-12')), findsNothing);
      expect(find.textContaining('Signed in on Pixel 7 since'), findsOneWidget);
      expect(find.text('Not signed in'), findsOneWidget);
    });

    testWidgets('asks "Log Asha out of Pixel 7?" and then logs them out', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha', device: 'Pixel 7')],
      );
      await _pump(tester, repo);

      await tester.tap(find.byKey(const Key('logout-11')));
      await tester.pumpAndSettle();
      expect(find.text('Log Asha out of Pixel 7?'), findsOneWidget);
      expect(repo.calls, isEmpty, reason: 'nothing happens before confirming');

      await tester.tap(find.text('LOG OUT').last);
      await tester.pumpAndSettle();
      expect(repo.calls, ['signOut:11']);
      expect(
        find.byKey(const Key('logout-11')),
        findsNothing,
        reason: 'list refreshed: no session now',
      );
      expect(find.text('Asha was logged out.'), findsOneWidget);
    });

    testWidgets('cancelling does nothing', (tester) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha', device: 'Pixel 7')],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('logout-11')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(find.byKey(const Key('logout-11')), findsOneWidget);
    });

    testWidgets(
      'still available after the period ended (a lost phone is a lost phone)',
      (tester) async {
        final repo = FakeTeamRepository(
          status: endedStatus(used: 1),
          members: [member('11', 'Asha', device: 'Pixel 7')],
        );
        await _pump(tester, repo);
        expect(find.byKey(const Key('logout-11')), findsOneWidget);
      },
    );
  });

  group('member menu', () {
    testWidgets('suspend asks first, then frees the seat', (tester) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha')],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('menu-11')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suspend'));
      await tester.pumpAndSettle();
      expect(find.text('Suspend Asha?'), findsOneWidget);
      await tester.tap(find.text('SUSPEND'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['suspend:11']);
      expect(find.text('Suspended'), findsOneWidget);
      expect(find.textContaining('1 of 2'), findsNothing, reason: 'now 0 of 2');
    });

    testWidgets('re-activate is disabled once the period ended', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: endedStatus(),
        members: [member('11', 'Asha', status: TeamMemberStatus.suspended)],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('menu-11')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Re-activate'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
    });

    testWidgets('remove asks first, then drops them from the list', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha')],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('menu-11')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Asha?'), findsOneWidget);
      await tester.tap(find.text('REMOVE'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['remove:11']);
      // Gone from the team, but still on record in the Removed section.
      expect(find.byKey(const Key('member-11')), findsNothing);
      expect(find.byKey(const Key('removed-11')), findsOneWidget);
      expect(find.text('Removed (1)'), findsOneWidget);
      expect(find.text('Removed on 3 Feb 2027'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
      expect(
        find.byKey(const Key('menu-11')),
        findsNothing,
        reason: 'no actions on a removed member',
      );
    });

    testWidgets(
      'removed members are listed after the team, with the team empty state',
      (tester) async {
        final gone = TeamMember(
          id: '12',
          name: 'Bala',
          email: 'bala@example.com',
          status: TeamMemberStatus.removed,
          removedAt: DateTime.utc(2027, 1, 20, 8),
        );
        final repo = FakeTeamRepository(
          status: trialStatus(used: 0),
          members: [gone],
        );
        await _pump(tester, repo);
        expect(find.byKey(const Key('team-empty')), findsOneWidget);
        expect(find.text('Removed (1)'), findsOneWidget);
        expect(find.text('Bala'), findsOneWidget);
        expect(find.text('Removed on 20 Jan 2027'), findsOneWidget);
        expect(find.byKey(const Key('member-12')), findsNothing);
        expect(find.byKey(const Key('restore-12')), findsOneWidget);
      },
    );

    TeamMember gone(String id, String name) => TeamMember(
      id: id,
      name: name,
      email: '${name.toLowerCase()}@example.com',
      status: TeamMemberStatus.removed,
      removedAt: DateTime.utc(2027, 1, 20, 8),
    );

    testWidgets('RESTORE asks first, then makes them active again', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 0),
        members: [gone('12', 'Bala')],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('restore-12')));
      await tester.pumpAndSettle();
      expect(find.text('Bring Bala back?'), findsOneWidget);
      expect(repo.calls, isEmpty, reason: 'nothing happens before confirming');
      await tester.tap(find.text('BRING BACK'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['restore:12']);
      // On the team again with a seat, and out of the Removed section.
      expect(find.byKey(const Key('member-12')), findsOneWidget);
      expect(find.byKey(const Key('removed-12')), findsNothing);
      expect(find.byKey(const Key('removed-heading')), findsNothing);
      expect(find.text('Active'), findsOneWidget);
      expect(find.textContaining('1 of 2 members'), findsOneWidget);
    });

    testWidgets('cancelling the RESTORE dialog changes nothing', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 0),
        members: [gone('12', 'Bala')],
      );
      await _pump(tester, repo);
      await tester.tap(find.byKey(const Key('restore-12')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(find.byKey(const Key('removed-12')), findsOneWidget);
    });

    testWidgets('RESTORE is off, with the reason, when both seats are taken', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 2),
        members: [
          member('11', 'Asha'),
          member('13', 'Chitra'),
          gone('12', 'Bala'),
        ],
      );
      await _pump(tester, repo);
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('restore-12')),
      );
      expect(button.onPressed, isNull);
      expect(find.textContaining('No free seat'), findsOneWidget);
    });

    testWidgets('RESTORE is off once the period has ended', (tester) async {
      final repo = FakeTeamRepository(
        status: endedStatus(used: 0),
        members: [gone('12', 'Bala')],
      );
      await _pump(tester, repo);
      final button = tester.widget<OutlinedButton>(
        find.byKey(const Key('restore-12')),
      );
      expect(button.onPressed, isNull);
      expect(find.text('The team period has ended.'), findsOneWidget);
    });

    testWidgets(
      'a refusal from the server reads as plain text and keeps them removed',
      (tester) async {
        final repo = FakeTeamRepository(
          status: trialStatus(used: 0),
          members: [gone('12', 'Bala')],
        )..failNext = const ApiFailure('x', errorCode: 'SEAT_LIMIT');
        await _pump(tester, repo);
        await tester.tap(find.byKey(const Key('restore-12')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BRING BACK'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('removed-12')), findsOneWidget);
        expect(find.byKey(const Key('member-12')), findsNothing);
      },
    );

    testWidgets('with nobody removed there is no Removed section', (
      tester,
    ) async {
      final repo = FakeTeamRepository(
        status: trialStatus(used: 1),
        members: [member('11', 'Asha')],
      );
      await _pump(tester, repo);
      expect(find.byKey(const Key('removed-heading')), findsNothing);
    });

    testWidgets(
      'reset password with a blank field shows the generated one, once',
      (tester) async {
        final repo = FakeTeamRepository(
          status: trialStatus(used: 1),
          members: [member('11', 'Asha')],
        );
        await _pump(tester, repo);
        await tester.tap(find.byKey(const Key('menu-11')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset password'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('RESET'));
        await tester.pumpAndSettle();
        expect(repo.calls, ['reset:11:-']);
        expect(find.text('New password set'), findsOneWidget);
        expect(find.text('Gen3ratedPw'), findsOneWidget);
        await tester.tap(find.text('DONE'));
        await tester.pumpAndSettle();
        expect(find.text('Gen3ratedPw'), findsNothing, reason: 'gone for good');
      },
    );

    testWidgets(
      'a server refusal reads as plain text (switching on the code)',
      (tester) async {
        final repo =
            FakeTeamRepository(
                status: trialStatus(used: 1),
                members: [member('11', 'Asha')],
              )
              ..failNext = const ApiFailure(
                'some english the server may reword',
                errorCode: 'WORKER_NOT_FOUND',
                statusCode: 404,
              );
        await _pump(tester, repo);
        await tester.tap(find.byKey(const Key('menu-11')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Suspend'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('SUSPEND'));
        await tester.pumpAndSettle();
        expect(find.textContaining('no longer exists'), findsOneWidget);
        expect(find.textContaining('server may reword'), findsNothing);
      },
    );
  });

  group('add member', () {
    Future<void> openForm(WidgetTester tester) async {
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Add team member'), findsWidgets);
    }

    testWidgets('validates name, email format and password length', (
      tester,
    ) async {
      final repo = FakeTeamRepository(status: trialStatus(used: 0));
      await _pump(tester, repo);
      await openForm(tester);

      await tester.tap(find.text('ADD MEMBER'));
      await tester.pumpAndSettle();
      expect(find.text('Enter their name'), findsOneWidget);
      expect(find.text('Enter their email address'), findsOneWidget);
      expect(find.text('Enter a password, or tap Generate'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Asha Kumar'),
        'Asha K',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@example.com'),
        'not-an-email',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'At least 8, with a letter and a number',
        ),
        'short1',
      );
      await tester.tap(find.text('ADD MEMBER'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(find.text('Use at least 8 characters'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'At least 8, with a letter and a number',
        ),
        'onlyletters',
      );
      await tester.tap(find.text('ADD MEMBER'));
      await tester.pumpAndSettle();
      expect(find.text('Include a letter and a number'), findsOneWidget);
      expect(
        repo.calls,
        isEmpty,
        reason: 'nothing sent while the form is invalid',
      );
    });

    testWidgets('success shows the password once, then returns to the list', (
      tester,
    ) async {
      final repo = FakeTeamRepository(status: trialStatus(used: 0));
      await _pump(tester, repo);
      await openForm(tester);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Asha Kumar'),
        '  Asha K ',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@example.com'),
        ' Asha@Example.com ',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'At least 8, with a letter and a number',
        ),
        'Memb3rPass1',
      );
      await tester.tap(find.text('ADD MEMBER'));
      await tester.pumpAndSettle();

      expect(repo.calls, [
        'add:Asha K:asha@example.com',
      ], reason: 'trimmed and lower-cased');
      expect(find.text('Team member added'), findsOneWidget);
      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Memb3rPass1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text('asha@example.com')),
        findsOneWidget,
      );

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Memb3rPass1'), findsNothing, reason: 'shown once');
      expect(
        find.text('Add team member'),
        findsNothing,
        reason: 'back on the list',
      );
      expect(find.text('Asha K'), findsOneWidget);
      expect(find.textContaining('1 of 2'), findsOneWidget);
    });

    testWidgets('Generate fills a password that passes the rule', (
      tester,
    ) async {
      final repo = FakeTeamRepository(status: trialStatus(used: 0));
      await _pump(tester, repo);
      await openForm(tester);
      await tester.tap(find.text('GENERATE A PASSWORD'));
      await tester.pump();
      final field = tester.widget<TextFormField>(
        find.widgetWithText(
          TextFormField,
          'At least 8, with a letter and a number',
        ),
      );
      final generated = field.controller!.text;
      expect(generated.length, 10);
      expect(RegExp('[A-Za-z]').hasMatch(generated), isTrue);
      expect(RegExp(r'\d').hasMatch(generated), isTrue);
    });

    testWidgets('EMAIL_IN_USE stays on the form with a plain message', (
      tester,
    ) async {
      final repo = FakeTeamRepository(status: trialStatus(used: 0))
        ..failNext = const ApiFailure(
          'x',
          errorCode: 'EMAIL_IN_USE',
          statusCode: 409,
        );
      await _pump(tester, repo);
      await openForm(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Asha Kumar'),
        'Asha',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'name@example.com'),
        'a@b.co',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'At least 8, with a letter and a number',
        ),
        'Memb3rPass1',
      );
      await tester.tap(find.text('ADD MEMBER'));
      await tester.pumpAndSettle();
      expect(find.textContaining('already has an account'), findsOneWidget);
      expect(find.text('Team member added'), findsNothing);
      expect(
        find.text('ADD MEMBER'),
        findsOneWidget,
        reason: 'still on the form',
      );
    });
  });
}
