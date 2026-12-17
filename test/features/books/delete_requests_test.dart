import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/books/data/repositories/delete_requests_repository_impl.dart';
import 'package:bookslane_app/features/books/domain/entities/book.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';
import 'package:bookslane_app/features/books/presentation/pages/books_hub_page.dart';
import 'package:bookslane_app/features/books/presentation/pages/delete_requests_page.dart';
import 'package:bookslane_app/features/books/presentation/providers/delete_requests_provider.dart';
import 'package:bookslane_app/features/books/presentation/widgets/delete_requests_banner.dart';

import 'delete_requests_support.dart';

Widget _app(Widget home, List<SingleChildWidget> providers) {
  final app = MaterialApp(theme: AppTheme.light, home: home);
  return providers.isEmpty
      ? app
      : MultiProvider(providers: providers, child: app);
}

Future<void> _page(
  WidgetTester tester,
  FakeDeleteRequests repo, {
  DeleteRequestsBadge? badge,
}) async {
  await tester.binding.setSurfaceSize(const Size(500, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    _app(
      ChangeNotifierProvider(
        create: (_) => DeleteRequestsProvider(repo, badge: badge)..load(),
        child: const DeleteRequestsPage(),
      ),
      const [],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('reading the server', () {
    test(
      'requests, their people, device and outcome are read; the count too',
      () {
        final list = parseDeleteRequests({
          'pending_count': 1,
          'data': [
            {
              'id': 3,
              'book_id': 9,
              'title': ' Dune ',
              'author': 'F. Herbert',
              'isbn': '9780306406157',
              'sku': 'D-1',
              'quantity': 14,
              'status': 'pending',
              'requested_by': {'id': 77, 'name': 'Asha'},
              'requested_device_name': 'Pixel 7',
              'requested_at': '2027-01-02T03:04:05.000Z',
              'decided_by': null,
              'decided_at': null,
            },
            {
              'id': 2,
              'book_id': 8,
              'title': 'Emma',
              'author': null,
              'isbn': null,
              'quantity': 0,
              'status': 'approved',
              'requested_by': {'id': 78, 'name': 'Ravi'},
              'requested_device_name': null,
              'requested_at': '2027-01-01T00:00:00.000Z',
              'decided_by': {'id': 5, 'name': 'Ashim'},
              'decided_at': '2027-01-01T01:00:00.000Z',
            },
          ],
        });
        expect(list.pendingCount, 1);
        final first = list.requests.first;
        expect(first.id, '3');
        expect(first.bookId, '9');
        expect(first.title, 'Dune');
        expect(first.quantity, 14);
        expect(first.isPending, isTrue);
        expect(first.requestedByName, 'Asha');
        expect(first.requestedDeviceName, 'Pixel 7');
        final second = list.requests.last;
        expect(second.status, DeleteRequestStatus.approved);
        expect(second.author, isNull);
        expect(second.decidedByName, 'Ashim');
        expect(second.decidedAt, isNotNull);
      },
    );

    test(
      'a count the server left out is counted from the rows; junk is refused',
      () {
        final list = parseDeleteRequests({
          'data': [
            {
              'id': 1,
              'book_id': 1,
              'title': 'A',
              'status': 'pending',
              'requested_by': {'name': 'x'},
            },
            {
              'id': 2,
              'book_id': 2,
              'title': 'B',
              'status': 'cancelled',
              'requested_by': {'name': 'x'},
            },
          ],
        });
        expect(list.pendingCount, 1);
        expect(() => parseDeleteRequests('nope'), throwsFormatException);
      },
    );
  });

  group('the provider', () {
    test('splits waiting from decided and tells the shared badge', () async {
      final repo = FakeDeleteRequests([
        request('1'),
        request('2', status: DeleteRequestStatus.cancelled, decidedBy: 'Ashim'),
        request('3', title: 'Emma'),
      ]);
      final badge = DeleteRequestsBadge(repo);
      final p = DeleteRequestsProvider(repo, badge: badge);
      await p.load();
      expect(p.waiting.map((r) => r.id), ['1', '3']);
      expect(p.decided.map((r) => r.id), ['2']);
      expect(badge.count, 2);
    });

    test('confirming reloads the list and lowers the badge', () async {
      final repo = FakeDeleteRequests([
        request('1'),
        request('3', title: 'Emma'),
      ]);
      final badge = DeleteRequestsBadge(repo);
      final p = DeleteRequestsProvider(repo, badge: badge);
      await p.load();
      expect(await p.approve(p.waiting.first), isNull);
      expect(repo.calls, contains('approve:1'));
      expect(p.waiting.map((r) => r.id), ['3']);
      expect(p.decided.single.status, DeleteRequestStatus.approved);
      expect(badge.count, 1);
      expect(p.busyId, isNull);
    });

    test('cancelling asks the cancel route, not the approve one', () async {
      final repo = FakeDeleteRequests([request('1')]);
      final p = DeleteRequestsProvider(repo);
      await p.load();
      expect(await p.cancel(p.waiting.single), isNull);
      expect(repo.calls, contains('cancel:1'));
      expect(repo.calls.where((c) => c.startsWith('approve')), isEmpty);
      expect(p.decided.single.status, DeleteRequestStatus.cancelled);
    });

    test('a refusal comes back as a message, and the list is reloaded to the truth', () async {
      final repo = FakeDeleteRequests([request('1')]);
      final p = DeleteRequestsProvider(repo);
      await p.load();
      repo.failNext = const ApiFailure('This request was already decided.');
      final reason = await p.approve(p.waiting.single);
      expect(reason, 'This request was already decided.');
      expect(repo.calls.where((c) => c == 'list').length, 2);
      expect(p.busyId, isNull);
    });

    test(
      'a failed first load keeps the error and is not marked loaded',
      () async {
        final repo = FakeDeleteRequests()
          ..failNext = const ApiFailure('No connection.');
        final p = DeleteRequestsProvider(repo);
        await p.load();
        expect(p.hasLoaded, isFalse);
        expect(p.error, 'No connection.');
      },
    );

    test('the badge stays quiet when the count cannot be read', () async {
      final repo = FakeDeleteRequests([request('1')])
        ..failNext = const ApiFailure('x');
      final badge = DeleteRequestsBadge(repo);
      await badge.load();
      expect(badge.count, 0);
      await badge.load();
      expect(badge.count, 1);
    });
  });

  group('the requests screen', () {
    testWidgets(
      'is a table of Book, Member and Status, with both buttons on a pending row',
      (tester) async {
        final repo = FakeDeleteRequests([request('1')]);
        await _page(tester, repo);
        expect(find.text('Waiting for you (1)'), findsOneWidget);
        expect(find.byKey(const Key('requests-table')), findsOneWidget);
        final header = find.byKey(const Key('requests-header'));
        for (final column in const ['Book', 'Member', 'Status']) {
          expect(
            find.descendant(of: header, matching: find.text(column)),
            findsOneWidget,
            reason: column,
          );
        }
        final row = find.byKey(const Key('request-1'));
        for (final cell in const ['Dune', 'F. Herbert', 'Asha', 'Pending']) {
          expect(
            find.descendant(of: row, matching: find.text(cell)),
            findsOneWidget,
            reason: cell,
          );
        }
        // Only the title and author describe the book; no copies, no phone.
        expect(find.textContaining('copies left'), findsNothing);
        expect(find.textContaining('Pixel 7'), findsNothing);
        expect(find.textContaining('asked'), findsNothing);
        final title = tester.widget<Text>(find.text('Dune'));
        expect(title.style!.color, Colors.black);
        // The exact time they asked, seconds included (03:30:45 UTC is 9:00:45 am IST).
        final asked = tester.widget<Text>(
          find.byKey(const Key('request-asked-1')),
        );
        expect(asked.data, '2 Jan 2027\n9:00:45 am');
        expect(find.byKey(const Key('request-approve-1')), findsOneWidget);
        expect(find.byKey(const Key('request-cancel-1')), findsOneWidget);
      },
    );

    testWidgets(
      'CONFIRM DELETE asks first, then deletes; "Not yet" does nothing',
      (tester) async {
        final repo = FakeDeleteRequests([request('1')]);
        await _page(tester, repo);

        await tester.tap(find.byKey(const Key('request-approve-1')));
        await tester.pumpAndSettle();
        expect(find.text('Delete this book?'), findsOneWidget);
        expect(find.textContaining('deleted for good'), findsOneWidget);
        await tester.tap(find.text('Not yet'));
        await tester.pumpAndSettle();
        expect(repo.calls.where((c) => c.startsWith('approve')), isEmpty);

        await tester.tap(find.byKey(const Key('request-approve-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-approve')));
        await tester.pumpAndSettle();
        expect(repo.calls, contains('approve:1'));
        expect(find.byKey(const Key('request-approve-1')), findsNothing);
        expect(find.byKey(const Key('request-outcome-1')), findsOneWidget);
        expect(find.text('Approved'), findsOneWidget);
        expect(find.textContaining('by Ashim'), findsOneWidget);
        expect(find.text('Pending'), findsNothing);
      },
    );

    testWidgets('CANCEL asks first, then brings the book back', (tester) async {
      final repo = FakeDeleteRequests([request('1')]);
      await _page(tester, repo);
      await tester.tap(find.byKey(const Key('request-cancel-1')));
      await tester.pumpAndSettle();
      expect(find.text('Keep this book?'), findsOneWidget);
      expect(repo.calls.where((c) => c.startsWith('cancel')), isEmpty);
      await tester.tap(find.byKey(const Key('confirm-cancel')));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('cancel:1'));
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Pending'), findsNothing);
      expect(find.byKey(const Key('request-approve-1')), findsNothing);
    });

    testWidgets('a refusal from the server is shown and the card updates', (
      tester,
    ) async {
      final repo = FakeDeleteRequests([request('1')]);
      await _page(tester, repo);
      repo.failNext = const ApiFailure('This request was already decided.');
      await tester.tap(find.byKey(const Key('request-approve-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-approve')));
      await tester.pumpAndSettle();
      expect(find.text('This request was already decided.'), findsOneWidget);
    });

    testWidgets('decided requests have no buttons', (tester) async {
      await _page(
        tester,
        FakeDeleteRequests([
          request(
            '2',
            status: DeleteRequestStatus.cancelled,
            decidedBy: 'Ashim',
            decidedAt: DateTime.utc(2027, 1, 3),
          ),
        ]),
      );
      expect(find.byKey(const Key('requests-none-waiting')), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.textContaining('by Ashim'), findsOneWidget);
      // 3 Jan 2027 00:00:00 UTC is 5:30:00 am IST, shown to the second.
      final decided = tester.widget<Text>(
        find.byKey(const Key('request-decided-2')),
      );
      expect(decided.data, '3 Jan 2027\n5:30:00 am');
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('an empty inbox explains itself', (tester) async {
      await _page(tester, FakeDeleteRequests());
      expect(find.byKey(const Key('requests-empty')), findsOneWidget);
    });

    testWidgets('a failed load offers Try again', (tester) async {
      final repo = FakeDeleteRequests([request('1')])
        ..failNext = const ApiFailure('No connection.');
      await _page(tester, repo);
      expect(find.text('No connection.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('requests-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Waiting for you (1)'), findsOneWidget);
    });
  });

  group('where the owner finds them', () {
    Future<void> hub(
      WidgetTester tester,
      FakeDeleteRequests repo, {
      bool member = false,
    }) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final auth = AuthProvider(AuthAs(member: member));
      await auth.bootstrap();
      final badge = DeleteRequestsBadge(repo);
      await badge.load();
      await tester.pumpWidget(
        _app(
          Scaffold(body: BooksHubPage(onSourceSelected: (BookSource _) {})),
          [
            ChangeNotifierProvider.value(value: auth),
            Provider<DeleteRequestsRepository>.value(value: repo),
            ChangeNotifierProvider.value(value: badge),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the Books hub shows a button with the number waiting, and it opens them',
      (tester) async {
        final repo = FakeDeleteRequests([
          request('1'),
          request('3', title: 'Emma'),
        ]);
        await hub(tester, repo);
        expect(find.text('Delete Requests — 2 waiting'), findsOneWidget);
        await tester.tap(find.byKey(const Key('open-delete-requests')));
        await tester.pumpAndSettle();
        expect(find.text('Waiting for you (2)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('request-cancel-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-cancel')));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
          find.text('Delete Requests — 1 waiting'),
          findsOneWidget,
          reason: 'the count follows the decision',
        );
      },
    );

    testWidgets('with nothing waiting the button is plain', (tester) async {
      await hub(tester, FakeDeleteRequests());
      expect(find.text('Delete Requests'), findsOneWidget);
    });

    testWidgets('Delete Requests and Team Activities are red cards with white '
        'text, laid out like the shelf cards', (tester) async {
      await hub(tester, FakeDeleteRequests());
      final store = tester.getSize(
        find
            .ancestor(
              of: find.text('My Store').first,
              matching: find.byType(Ink),
            )
            .first,
      );
      for (final key in const ['open-delete-requests', 'open-activity']) {
        final card = find.byKey(Key(key));
        expect(card, findsOneWidget, reason: key);
        final ink = tester.widget<Ink>(
          find.descendant(of: card, matching: find.byType(Ink)),
        );
        final deco = ink.decoration! as BoxDecoration;
        expect(deco.color, AppPalette.red500, reason: key);
        expect(deco.gradient, isNull, reason: key);
        expect(deco.borderRadius, AppRadius.xlAll, reason: key);
        // Full width, the same as My Store's card.
        expect(tester.getSize(card).width, store.width, reason: key);
      }
      for (final text in const [
        'Delete Requests',
        'Book delete requests',
        'Team Activities',
        'Changes made on book information',
      ]) {
        final style = tester.widget<Text>(find.text(text)).style!;
        expect(style.color, Colors.white, reason: text);
      }
      expect(find.textContaining('who edited'), findsNothing);
    });

    testWidgets('a team member never sees the button', (tester) async {
      await hub(tester, FakeDeleteRequests([request('1')]), member: true);
      expect(find.byKey(const Key('open-delete-requests')), findsNothing);
    });

    testWidgets('the dashboard notice counts them and opens the screen', (
      tester,
    ) async {
      final repo = FakeDeleteRequests([request('1'), request('3')]);
      final badge = DeleteRequestsBadge(repo);
      await badge.load();
      await tester.pumpWidget(
        _app(const Scaffold(body: DeleteRequestsBanner()), [
          Provider<DeleteRequestsRepository>.value(value: repo),
          ChangeNotifierProvider.value(value: badge),
        ]),
      );
      expect(
        find.text('2 delete requests are waiting for you'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('delete-requests-banner')));
      await tester.pumpAndSettle();
      expect(find.text('Waiting for you (2)'), findsOneWidget);
    });

    testWidgets('no notice when nothing waits', (tester) async {
      final repo = FakeDeleteRequests();
      await tester.pumpWidget(
        _app(const Scaffold(body: DeleteRequestsBanner()), [
          ChangeNotifierProvider(create: (_) => DeleteRequestsBadge(repo)),
        ]),
      );
      expect(find.byKey(const Key('delete-requests-banner')), findsNothing);
    });
  });
}
