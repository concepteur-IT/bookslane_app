import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/isbn_autofill.dart';

void main() {
  group('shortDescriptionFrom', () {
    test('a short text is kept whole', () {
      expect(shortDescriptionFrom('A short blurb.'), 'A short blurb.');
    });

    test('a long one is cut at the end of a sentence', () {
      final text = '${'First sentence here. ' * 10}${'And a much longer tail ' * 30}';
      final short = shortDescriptionFrom(text);
      expect(short.length, lessThanOrEqualTo(250));
      expect(short.endsWith('.'), isTrue);
    });

    test('with no sentence end it cuts at a word and adds an ellipsis', () {
      final short = shortDescriptionFrom('word ' * 100);
      expect(short.length, lessThanOrEqualTo(251));
      expect(short.endsWith('…'), isTrue);
    });

    test('runs of whitespace and newlines are collapsed', () {
      expect(shortDescriptionFrom('One\n\n  two\tthree'), 'One two three');
    });
  });

  group('matchCategory', () {
    const options = [
      BookCategory(id: 1, name: 'Poem'),
      BookCategory(id: 2, name: 'Fiction'),
    ];

    test('finds a category named inside a free-text subject', () {
      expect(matchCategory(options, ['Fiction / Classics'])?.id, 2);
    });

    test('is case-insensitive and null when nothing matches', () {
      expect(matchCategory(options, ['fiction'])?.id, 2);
      expect(matchCategory(options, ['Cooking']), isNull);
      expect(matchCategory(options, const []), isNull);
    });
  });
}
