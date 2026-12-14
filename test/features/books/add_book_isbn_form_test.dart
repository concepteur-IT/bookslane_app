import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/books/presentation/widgets/add_book.dart';

import 'test_categories.dart';

const _found = IsbnLookup(
  isbn: '9780306406157',
  found: true,
  alreadyInStore: false,
  title: 'Pather Panchali',
  subtitle: 'Song of the Road',
  author: 'Bibhutibhushan Bandyopadhyay',
  description: 'A classic novel.',
  language: 'bn',
  categories: ['Poem and verse'],
);

void main() {
  String? scanned;
  final looked = <String>[];

  Future<void> pumpForm(
    WidgetTester tester, {
    String? scan = '9780306406157',
    IsbnLookup result = _found,
    bool failLookup = false,
  }) async {
    scanned = scan;
    looked.clear();
    await tester.binding.setSurfaceSize(const Size(500, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: AppSpacing.pagePadding,
            child: AddBookForm(
              categories: testCategories,
              onSubmit: (_) async {},
              scanIsbn: (_) async => scanned,
              lookupIsbn: (isbn) async {
                looked.add(isbn);
                if (failLookup) throw const ApiFailure('Could not reach the server.');
                return result;
              },
            ),
          ),
        ),
      ),
    );
  }

  String textOf(WidgetTester tester, String hint) => tester
      .widget<TextFormField>(find.widgetWithText(TextFormField, hint))
      .controller!
      .text;

  Future<void> scan(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('isbn-scan')));
    await tester.tap(find.byKey(const Key('isbn-scan')));
    await tester.pumpAndSettle();
  }

  testWidgets('scanning fills the ISBN, title, subtitle, author, description and language', (tester) async {
    await pumpForm(tester);
    await scan(tester);

    expect(looked, ['9780306406157']);
    expect(textOf(tester, 'Optional, 10 or 13 digits'), '9780306406157');
    expect(textOf(tester, 'The Guide'), 'Pather Panchali');
    expect(textOf(tester, 'Optional'), 'Song of the Road');
    expect(textOf(tester, 'R. K. Narayan'), 'Bibhutibhushan Bandyopadhyay');
    expect(textOf(tester, 'What is this book about?'), 'A classic novel.');
    expect(find.text('Bengali'), findsOneWidget);
    expect(find.text('Filled in from the ISBN. Please check the details.'), findsOneWidget);
  });

  testWidgets('what the user already typed is not overwritten', (tester) async {
    await pumpForm(tester);
    final title = find.widgetWithText(TextFormField, 'The Guide');
    await tester.enterText(title, 'My own title');
    await tester.pump();

    await scan(tester);

    expect(find.widgetWithText(TextFormField, 'My own title'), findsOneWidget);
    // The empty fields were still filled.
    expect(textOf(tester, 'R. K. Narayan'), 'Bibhutibhushan Bandyopadhyay');
  });

  testWidgets('a book already in the store is reported and nothing is filled', (tester) async {
    await pumpForm(
      tester,
      result: const IsbnLookup(isbn: '9780306406157', found: true, alreadyInStore: true, title: 'Pather Panchali'),
    );
    await scan(tester);

    expect(find.text('A book with this ISBN is already in your store.'), findsOneWidget);
    expect(textOf(tester, 'The Guide'), '');
  });

  testWidgets('an unknown ISBN says so and leaves the form for the user', (tester) async {
    await pumpForm(
      tester,
      result: const IsbnLookup(isbn: '9780306406157', found: false, alreadyInStore: false),
    );
    await scan(tester);

    expect(find.text('No details found for this ISBN. Please fill in the form by hand.'), findsOneWidget);
    expect(textOf(tester, 'Optional, 10 or 13 digits'), '9780306406157');
    expect(textOf(tester, 'The Guide'), '');
  });

  testWidgets('a failed request shows the reason', (tester) async {
    await pumpForm(tester, failLookup: true);
    await scan(tester);
    expect(find.text('Could not reach the server.'), findsOneWidget);
  });

  testWidgets('backing out of the scanner changes nothing', (tester) async {
    await pumpForm(tester, scan: null);
    await scan(tester);
    expect(looked, isEmpty);
    expect(textOf(tester, 'Optional, 10 or 13 digits'), '');
  });

  testWidgets('a typed ISBN can be looked up with the search button', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Optional, 10 or 13 digits'), '0-306-40615-2');
    await tester.pump();
    await tester.tap(find.byKey(const Key('isbn-lookup')));
    await tester.pumpAndSettle();

    // Looked up by its canonical ISBN-13.
    expect(looked, ['9780306406157']);
    expect(textOf(tester, 'The Guide'), 'Pather Panchali');
  });

  testWidgets('a bad ISBN is refused before anything is sent; an empty one is fine', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Optional, 10 or 13 digits'), '12345');
    await tester.ensureVisible(find.text('ADD BOOK'));
    await tester.tap(find.text('ADD BOOK'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid 10 or 13 digit ISBN'), findsOneWidget);

    await tester.tap(find.byKey(const Key('isbn-lookup')));
    await tester.pumpAndSettle();
    expect(looked, isEmpty);
    expect(find.text('Enter a valid 10 or 13 digit ISBN first.'), findsOneWidget);
  });

  testWidgets('a category is picked when its name appears in the subjects', (tester) async {
    await pumpForm(tester);
    await scan(tester);
    expect(find.text('Poem'), findsOneWidget);
  });

  testWidgets('no category is guessed when none of the subjects match', (tester) async {
    await pumpForm(
      tester,
      result: const IsbnLookup(isbn: '9780306406157', found: true, alreadyInStore: false, title: 'X', categories: ['Cooking']),
    );
    await scan(tester);
    expect(find.text('Poem'), findsNothing);
    expect(find.text('Please select a category'), findsNothing);
  });
}
