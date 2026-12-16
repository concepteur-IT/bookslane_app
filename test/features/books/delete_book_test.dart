import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/filters/catalog_filters.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/books/domain/entities/book.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';
import 'package:bookslane_app/features/books/domain/entities/book_detail.dart';
import 'package:bookslane_app/features/books/domain/entities/book_draft.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/books/domain/repositories/books_repository.dart';
import 'package:bookslane_app/features/books/presentation/pages/book_list_page.dart';
import 'package:bookslane_app/features/books/presentation/widgets/book_card.dart';

import 'delete_requests_support.dart';

/// A shelf of books held in memory, so deleting one really takes it off the
/// list the page reloads.
class _Shelf implements BooksRepository {
  final books = <Book>[
    Book(
      id: '1',
      title: 'Malgudi Nights',
      subtitle: 'Stories',
      price: 19950,
      stock: 8,
      isActive: true,
      addedOn: DateTime(2026, 1, 1),
    ),
    Book(
      id: '2',
      title: 'Pather Panchali',
      subtitle: 'A novel',
      price: 25000,
      stock: 3,
      isActive: true,
      addedOn: DateTime(2026, 1, 2),
    ),
  ];
  final deleted = <String>[];
  ApiFailure? failure;

  @override
  Future<void> deleteBook(String id) async {
    if (failure != null) throw failure!;
    deleted.add(id);
    books.removeWhere((b) => b.id == id);
  }

  @override
  Future<BookPage> fetchBooks({
    required int page,
    int limit = 10,
    String? search,
    CatalogFilters filters = const CatalogFilters(),
    BookSort sort = BookSort.initial,
  }) async => BookPage(
    items: List.of(books),
    page: 1,
    limit: limit,
    total: books.length,
    totalPages: 1,
    hasNext: false,
  );

  @override
  Future<FilterFacets> fetchFilters(
    CatalogFilters filters, {
    String? search,
  }) async => const FilterFacets(total: 0);

  @override
  Future<List<BookCategory>> fetchCategories() async => const [];

  @override
  Future<IsbnLookup> lookupIsbn(String isbn) => throw UnimplementedError();

  @override
  Future<BookDetail> getBook(String id) => throw UnimplementedError();

  @override
  Future<Book> createBook(BookDraft draft) => throw UnimplementedError();

  @override
  Future<Book> updateBook(String id, BookDraft draft) =>
      throw UnimplementedError();

  @override
  Future<Book> setActive({required String id, required bool isActive}) =>
      throw UnimplementedError();
}

void main() {
  late _Shelf shelf;

  Future<void> pumpList(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    shelf = _Shelf();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Provider<BooksRepository>.value(
          value: shelf,
          child: const BookListPage(source: BookSource.store),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('every book row has a delete icon', (tester) async {
    await pumpList(tester);
    expect(find.byTooltip('Delete'), findsNWidgets(2));
  });

  testWidgets('asks first, and says orders are kept', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete this book?'), findsOneWidget);
    expect(find.textContaining('Malgudi Nights'), findsWidgets);
    expect(
      find.textContaining('Orders that include it are kept'),
      findsOneWidget,
    );
    expect(shelf.deleted, isEmpty); // nothing happens until it is confirmed
  });

  testWidgets('Cancel keeps the book', (tester) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(shelf.deleted, isEmpty);
    expect(find.byType(BookCard), findsNWidgets(2));
  });

  testWidgets('Delete removes the book from the server and the list', (
    tester,
  ) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(shelf.deleted, ['1']);
    expect(find.byType(BookCard), findsOneWidget);
    expect(find.text('Malgudi Nights'), findsNothing);
    expect(find.text('Pather Panchali'), findsWidgets);
    expect(find.text('Malgudi Nights deleted.'), findsOneWidget);
  });

  testWidgets('a refused delete shows the reason and keeps the book', (
    tester,
  ) async {
    await pumpList(tester);
    shelf.failure = const ApiFailure('Book not found.');
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Book not found.'), findsOneWidget);
    expect(find.byType(BookCard), findsNWidgets(2));
  });

  group('a team member', () {
    late FakeDeleteRequests requests;

    Future<void> pumpAsMember(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      shelf = _Shelf();
      // What the server does: the asked-for book leaves the shelf at once.
      requests = FakeDeleteRequests()
        ..onAsk = (id) => shelf.books.removeWhere((b) => b.id == id);
      final auth = AuthProvider(AuthAs(member: true));
      await auth.bootstrap();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<BooksRepository>.value(value: shelf),
            Provider<DeleteRequestsRepository>.value(value: requests),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookListPage(source: BookSource.store),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('still sees the bin, and it asks the owner instead', (
      tester,
    ) async {
      await pumpAsMember(tester);
      expect(find.byTooltip('Delete'), findsNWidgets(2));
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      expect(find.text('Ask the owner to delete?'), findsOneWidget);
      expect(
        find.textContaining('hidden now and sent to the shop owner'),
        findsOneWidget,
      );
      expect(find.textContaining('deleted for good'), findsNothing);
      expect(requests.asked, isEmpty); // nothing happens until it is confirmed
    });

    testWidgets(
      'confirming sends the request, never a delete, and the book leaves the list',
      (tester) async {
        await pumpAsMember(tester);
        await tester.tap(find.byTooltip('Delete').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-delete')));
        await tester.pumpAndSettle();

        expect(requests.asked, ['1']);
        expect(
          shelf.deleted,
          isEmpty,
          reason: 'a member can never delete outright',
        );
        expect(find.byType(BookCard), findsOneWidget);
        expect(find.text('Malgudi Nights'), findsNothing);
        expect(
          find.textContaining('sent to the shop owner to confirm'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Cancel sends nothing and keeps the book', (tester) async {
      await pumpAsMember(tester);
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(requests.asked, isEmpty);
      expect(find.byType(BookCard), findsNWidgets(2));
    });

    testWidgets('a refusal shows the reason and keeps the list', (
      tester,
    ) async {
      await pumpAsMember(tester);
      requests.failNext = const ApiFailure('Book not found.');
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Book not found.'), findsOneWidget);
      expect(find.byType(BookCard), findsNWidgets(2));
    });
  });

  testWidgets('the owner still deletes outright, with no request', (
    tester,
  ) async {
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete this book?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(shelf.deleted, ['1']);
  });
}
