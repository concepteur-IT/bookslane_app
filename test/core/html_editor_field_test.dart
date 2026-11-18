import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/core/widgets/html_editor_field.dart';

String roundTrip(String html) =>
    deltaToHtml(Document.fromDelta(htmlToDelta(html)));

void main() {
  test('blank input is an empty description, not <p></p>', () {
    expect(roundTrip(''), '');
    expect(roundTrip('   '), '');
    expect(deltaToHtml(Document()), '');
  });

  test('bold, italic and underline survive a load and save', () {
    final html = roundTrip(
      '<p>Plain <strong>bold</strong> <em>slanted</em> <u>under</u></p>',
    );
    expect(html, contains('<strong>bold</strong>'));
    expect(html, contains('<em>slanted</em>'));
    expect(html, contains('<u>under</u>'));
  });

  test('bullet and numbered lists survive', () {
    final html = roundTrip(
      '<ul><li>one</li><li>two</li></ul><ol><li>first</li></ol>',
    );
    expect(html, contains('<ul>'));
    expect(html, contains('<ol>'));
    expect(html, contains('one'));
    expect(html, contains('first'));
  });

  test('old plain-text descriptions keep their line breaks and text', () {
    final html = roundTrip('Line one\nSale & more, 5 < 6');
    expect(html, contains('Line one'));
    expect(html, contains('Sale &amp; more, 5 &lt; 6'));
    expect(html.contains('</p><p>') || html.contains('<br'), isTrue);
  });

  test('what thinkerslane already stores loads as readable text', () {
    final doc = Document.fromDelta(htmlToDelta('<div>Short text test</div>'));
    expect(doc.toPlainText().trim(), 'Short text test');
  });
}
