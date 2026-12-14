/// What the API knows about an ISBN — `GET /v1/books/isbn/:isbn`. Used to
/// prefill the Add Book form after a scan.
class IsbnLookup {
  const IsbnLookup({
    required this.isbn,
    required this.found,
    required this.alreadyInStore,
    this.title = '',
    this.subtitle = '',
    this.author = '',
    this.description = '',
    this.language = '',
    this.publisher = '',
    this.pageCount,
    this.categories = const [],
  });

  /// The canonical ISBN-13 that was looked up.
  final String isbn;

  /// False when no public source knew the book: the user fills the form by hand.
  final bool found;

  /// True when the signed-in store already has a book with this ISBN.
  final bool alreadyInStore;

  final String title;
  final String subtitle;
  final String author;
  final String description;

  /// 'en', 'bn', … or '' when unknown.
  final String language;
  final String publisher;
  final int? pageCount;

  /// Subjects the source filed the book under, as free text.
  final List<String> categories;

  factory IsbnLookup.fromJson(Map<String, dynamic> json) {
    String s(Object? v) => v is String ? v.trim() : '';
    return IsbnLookup(
      isbn: s(json['isbn']),
      found: json['found'] == true,
      alreadyInStore: json['already_in_store'] == true,
      title: s(json['title']),
      subtitle: s(json['subtitle']),
      author: s(json['author']),
      description: s(json['description']),
      language: s(json['language']),
      publisher: s(json['publisher']),
      pageCount: json['page_count'] is int ? json['page_count'] as int : null,
      categories: [
        if (json['categories'] is List)
          for (final c in json['categories'] as List)
            if (c is String && c.trim().isNotEmpty) c.trim(),
      ],
    );
  }
}
