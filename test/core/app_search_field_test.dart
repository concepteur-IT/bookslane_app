import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(8), child: child),
  ),
);

void main() {
  group('AppSearchField scan icon', () {
    testWidgets('no scanner, no icon: the plain search box is unchanged', (
      tester,
    ) async {
      await tester.pumpWidget(_host(AppSearchField(onChanged: (_) {})));
      expect(find.byKey(const Key('search-scan')), findsNothing);
    });

    testWidgets('a scanned code is typed into the box and searched at once', (
      tester,
    ) async {
      final searched = <String>[];
      await tester.pumpWidget(
        _host(
          AppSearchField(
            onChanged: searched.add,
            scanner: (_) async => '9780306406157',
          ),
        ),
      );
      expect(find.byKey(const Key('search-scan')), findsOneWidget);
      await tester.tap(find.byKey(const Key('search-scan')));
      await tester.pumpAndSettle();
      expect(searched, [
        '9780306406157',
      ], reason: 'the search runs with the ISBN, no extra tap');
      expect(
        find.text('9780306406157'),
        findsOneWidget,
        reason: 'and the box shows what was searched',
      );
    });

    testWidgets('backing out of the camera changes nothing', (tester) async {
      final searched = <String>[];
      await tester.pumpWidget(
        _host(
          AppSearchField(onChanged: searched.add, scanner: (_) async => null),
        ),
      );
      await tester.enterText(find.byType(TextField), 'dune');
      searched.clear();
      await tester.tap(find.byKey(const Key('search-scan')));
      await tester.pumpAndSettle();
      expect(searched, isEmpty);
      expect(find.text('dune'), findsOneWidget);
    });

    testWidgets(
      'a scan replaces what was typed, and × clears it and searches for nothing',
      (tester) async {
        final searched = <String>[];
        await tester.pumpWidget(
          _host(
            AppSearchField(
              onChanged: searched.add,
              scanner: (_) async => '9780306406157',
            ),
          ),
        );
        expect(
          find.byKey(const Key('search-clear')),
          findsNothing,
          reason: 'nothing to clear yet',
        );
        await tester.enterText(find.byType(TextField), 'dune');
        await tester.tap(find.byKey(const Key('search-scan')));
        await tester.pumpAndSettle();
        expect(find.text('dune'), findsNothing);
        expect(find.text('9780306406157'), findsOneWidget);
        await tester.tap(find.byKey(const Key('search-clear')));
        await tester.pumpAndSettle();
        expect(searched.last, '');
        expect(find.text('9780306406157'), findsNothing);
        expect(find.byKey(const Key('search-clear')), findsNothing);
      },
    );

    testWidgets('works with a controller the caller owns', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      String? last;
      await tester.pumpWidget(
        _host(
          AppSearchField(
            controller: controller,
            onChanged: (v) => last = v,
            scanner: (_) async => '9780306406157',
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('search-scan')));
      await tester.pumpAndSettle();
      expect(controller.text, '9780306406157');
      expect(last, '9780306406157');
    });

    testWidgets('the list toolbar passes the scanner through', (tester) async {
      String? last;
      await tester.pumpWidget(
        _host(
          ListToolbar(
            onSearchChanged: (v) => last = v,
            onFilterPressed: () {},
            onSortPressed: () {},
            scanner: (_) async => '9780306406157',
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('search-scan')));
      await tester.pumpAndSettle();
      expect(last, '9780306406157');
    });
  });
}
