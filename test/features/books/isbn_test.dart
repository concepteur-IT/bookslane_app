import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/features/books/domain/entities/book_draft.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/isbn.dart';

import 'test_categories.dart';

void main() {
  test('cleans spaces and hyphens and upper-cases X', () {
    expect(cleanIsbn(' 978-0-306 40615-7 '), '9780306406157');
    expect(cleanIsbn('0-8044-2957-x'), '080442957X');
  });

  test('a valid ISBN-13 is kept; a valid ISBN-10 becomes the same book as 13', () {
    expect(toIsbn13('978-0-306-40615-7'), '9780306406157');
    expect(toIsbn13('0306406152'), '9780306406157');
    expect(toIsbn13('0-8044-2957-X'), '9780804429573');
  });

  test('a wrong check digit, wrong length or junk is not an ISBN', () {
    expect(toIsbn13('9780306406158'), isNull);
    expect(toIsbn13('0306406153'), isNull);
    expect(toIsbn13('12345'), isNull);
    expect(toIsbn13('hello'), isNull);
    expect(toIsbn13(''), isNull);
  });

  test('a draft sends the ISBN, and an empty one means none', () {
    const draft = BookDraft(
      title: 'T',
      sku: '',
      isbn: '9780306406157',
      author: 'A',
      language: BookLanguage.english,
      category: testNonFiction,
      binding: BookBinding.hardcover,
      price: 1,
      quantity: 1,
      status: BookStatus.active,
    );
    expect(draft.toJson()['isbn'], '9780306406157');
    expect(draft.toJson()['sku'], '');
  });
}
