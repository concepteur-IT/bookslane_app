import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/presentation/pages/add_product_page.dart';

const _found = IsbnLookup(
  isbn: '9780306406157',
  found: true,
  alreadyInStore: false,
  title: 'Pather Panchali',
  author: 'Bibhutibhushan Bandyopadhyay',
  description:
      'A classic novel of a Bengali village. It follows a family through '
      'poverty, drought and loss across many seasons, with a patience and '
      'tenderness that made it famous around the world. The household of '
      'Harihar and Sarbojaya is drawn in small, exact detail, from the '
      'mango orchard to the monsoon. And through it all runs the wonder of '
      'a child seeing the world for the first time.',
  language: 'bn',
  pageCount: 320,
  categories: ['Fiction / Classics'],
);

void main() {
  final looked = <String>[];

  Future<void> pump(
    WidgetTester t, {
    String? scan = '9780306406157',
    IsbnLookup result = _found,
    bool fail = false,
    EditableProduct? initial,
  }) async {
    looked.clear();
    t.view.physicalSize = const Size(900, 7000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        home: AddProductPage(
          loadCategories: () async => const [
            BookCategory(id: 967, name: 'Literature'),
            BookCategory(id: 968, name: 'Fiction'),
          ],
          initial: initial,
          scanIsbn: (_) async => scan,
          lookupIsbn: (isbn) async {
            looked.add(isbn);
            if (fail) throw const ApiFailure('Could not reach the server.');
            return result;
          },
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  String textOf(WidgetTester t, String hint) => t
      .widget<TextFormField>(find.widgetWithText(TextFormField, hint))
      .controller!
      .text;

  Future<void> scan(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const Key('isbn-scan')));
    await t.tap(find.byKey(const Key('isbn-scan')));
    await t.pumpAndSettle();
  }

  testWidgets('the offered price field is gone', (t) async {
    await pump(t);
    // Labels are drawn upper-case, so match without regard to case.
    Finder labelled(String word) => find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data ?? w.textSpan?.toPlainText() ?? '').toLowerCase().contains(
            word,
          ),
    );
    expect(labelled('offered'), findsNothing);
    expect(labelled('price'), findsOneWidget);
  });

  testWidgets('scanning fills the name, author, pages, both descriptions, '
      'language and category', (t) async {
    await pump(t);
    await scan(t);

    expect(looked, ['9780306406157']);
    expect(textOf(t, '9788193390464'), '9780306406157');
    expect(textOf(t, 'Book title'), 'Pather Panchali');
    expect(textOf(t, 'Dr. Vibha Manoj Sharma'), 'Bibhutibhushan Bandyopadhyay');
    // The description is in both editors: the whole text, and its opening.
    // (The rich-text editors draw their text as rich text.)
    expect(
      find.textContaining(
        'A classic novel of a Bengali village.',
        findRichText: true,
      ),
      findsNWidgets(2),
    );
    expect(
      find.textContaining('wonder of a child', findRichText: true),
      findsOneWidget, // only the long one has the tail
    );
    expect(find.text('Bengali'), findsOneWidget);
    expect(find.text('Fiction'), findsOneWidget);
    expect(
      find.text('Filled in from the ISBN. Please check the details.'),
      findsOneWidget,
    );
  });

  testWidgets('what the user already typed is not overwritten', (t) async {
    await pump(t);
    await t.enterText(find.widgetWithText(TextFormField, 'Book title'), 'Mine');
    await t.pump();
    await scan(t);

    expect(find.widgetWithText(TextFormField, 'Mine'), findsOneWidget);
    expect(textOf(t, 'Dr. Vibha Manoj Sharma'), 'Bibhutibhushan Bandyopadhyay');
  });

  testWidgets('a second scan replaces what the first filled in', (t) async {
    await pump(t);
    await scan(t);
    expect(textOf(t, 'Book title'), 'Pather Panchali');

    // Same form, another book: the look-up fills the fields again.
    await t.enterText(
      find.widgetWithText(TextFormField, 'Book title'),
      'Edited by hand',
    );
    await t.pump();
    await scan(t);
    // ...but not a value the user changed since.
    expect(textOf(t, 'Book title'), 'Edited by hand');
  });

  testWidgets('an unknown ISBN says so and leaves the form for the user', (
    t,
  ) async {
    await pump(
      t,
      result: const IsbnLookup(
        isbn: '9780306406157',
        found: false,
        alreadyInStore: false,
      ),
    );
    await scan(t);
    expect(
      find.text(
        'No details found for this ISBN. Please fill in the form by hand.',
      ),
      findsOneWidget,
    );
    expect(textOf(t, '9788193390464'), '9780306406157');
    expect(textOf(t, 'Book title'), '');
  });

  testWidgets('a failed request shows the reason', (t) async {
    await pump(t, fail: true);
    await scan(t);
    expect(find.text('Could not reach the server.'), findsOneWidget);
  });

  testWidgets('backing out of the scanner changes nothing', (t) async {
    await pump(t, scan: null);
    await scan(t);
    expect(looked, isEmpty);
    expect(textOf(t, '9788193390464'), '');
  });

  testWidgets('a typed ISBN is looked up by its canonical ISBN-13', (t) async {
    await pump(t);
    await t.enterText(
      find.widgetWithText(TextFormField, '9788193390464'),
      '0-306-40615-2',
    );
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('isbn-lookup')));
    await t.tap(find.byKey(const Key('isbn-lookup')));
    await t.pumpAndSettle();
    expect(looked, ['9780306406157']);
    expect(textOf(t, 'Book title'), 'Pather Panchali');
  });

  testWidgets('an invalid ISBN is not looked up', (t) async {
    await pump(t);
    await t.enterText(
      find.widgetWithText(TextFormField, '9788193390464'),
      '12345',
    );
    await t.pump();
    await t.ensureVisible(find.byKey(const Key('isbn-lookup')));
    await t.tap(find.byKey(const Key('isbn-lookup')));
    await t.pumpAndSettle();
    expect(looked, isEmpty);
    expect(
      find.text('Enter a valid 10 or 13 digit ISBN first.'),
      findsOneWidget,
    );
  });

  group('ISBN check digit', () {
    const message = 'Enter a valid 10 or 13 digit ISBN';

    Future<void> typeIsbn(WidgetTester t, String isbn) async {
      await t.enterText(
        find.widgetWithText(TextFormField, '9788193390464'),
        isbn,
      );
      await t.pump();
      await t.ensureVisible(find.text('ADD BOOK'));
      await t.tap(find.text('ADD BOOK'));
      await t.pumpAndSettle();
    }

    testWidgets('an arbitrary 10 or 13 digit number is refused', (t) async {
      for (final isbn in ['1234567890', '9781234567890', '0306406153']) {
        await pump(t);
        await typeIsbn(t, isbn);
        expect(find.text(message), findsOneWidget, reason: isbn);
      }
    });

    testWidgets('real ISBNs pass, however they are written', (t) async {
      for (final isbn in [
        '0306406152',
        '9780306406157',
        '978-0-306-40615-7',
        '0-8044-2957-x',
        '',
      ]) {
        await pump(t);
        await typeIsbn(t, isbn);
        expect(find.text(message), findsNothing, reason: isbn);
      }
    });

    EditableProduct book(String isbn) => EditableProduct(
      id: 7,
      isbn: isbn,
      name: 'Old book',
      shortDescription: '',
      longDescription: '',
      resourceType: ResourceType.author,
      resourceName: 'A',
      categoryId: 967,
      language: 'EN',
      active: true,
      pageNumber: 0,
      price: 100,
      offeredPrice: 0,
      quantity: 1,
      binding: '',
      width: 0,
      height: 0,
      length: 0,
      weight: 0,
      images: const [ProductImage(path: '2025/01/a.jpg')],
    );

    testWidgets(
      'editing an older book with an invalid ISBN is not blocked while it is unchanged',
      (t) async {
        await pump(t, initial: book('1234567890'));
        await t.ensureVisible(find.text('SAVE CHANGES'));
        await t.tap(find.text('SAVE CHANGES'));
        await t.pumpAndSettle();
        expect(find.text(message), findsNothing);
      },
    );

    testWidgets('...but a changed ISBN must be a real one', (t) async {
      await pump(t, initial: book('1234567890'));
      await t.enterText(
        find.widgetWithText(TextFormField, '1234567890'),
        '1234567891',
      );
      await t.pump();
      await t.ensureVisible(find.text('SAVE CHANGES'));
      await t.tap(find.text('SAVE CHANGES'));
      await t.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    });
  });
}
