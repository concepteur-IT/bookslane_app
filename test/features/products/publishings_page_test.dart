import 'package:bookslane_app/core/filters/catalog_filters.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/books/domain/repositories/books_repository.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/domain/repositories/products_repository.dart';
import 'package:bookslane_app/features/products/presentation/pages/publishings_page.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_card.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_details_dialog.dart';

import '../books/delete_requests_support.dart' show AuthAs;
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Product _product({int id = 3244, String name = 'Baitalik', int stock = 12}) =>
    Product(
      id: id,
      name: name,
      author: 'Rabindranath Tagore',
      code: 'BK-$id',
      price: 250,
      stock: stock,
      isActive: true,
    );

/// Only the categories call is used (by the edit form's dropdown).
class _FakeBooks implements BooksRepository {
  @override
  Future<IsbnLookup> lookupIsbn(String isbn) async =>
      throw UnimplementedError('lookupIsbn');

  @override
  Future<List<BookCategory>> fetchCategories() async => const [
    BookCategory(id: 962, name: 'Fiction'),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeProductsRepository implements ProductsRepository {
  /// Every product a delete request was filed for; [deleteFailure] makes it fail.
  final List<int> deleteRequests = [];
  ApiFailure? deleteFailure;

  @override
  Future<void> requestDelete(int productId) async {
    if (deleteFailure != null) throw deleteFailure!;
    deleteRequests.add(productId);
  }

  @override
  Future<IsbnLookup> lookupIsbn(String isbn) =>
      throw UnimplementedError('lookupIsbn');

  @override
  Future<int> createProduct(ProductDraft draft) async => 1;

  FakeProductsRepository({List<Product>? items, this.failure})
    : items = items ?? [_product()];

  List<Product> items;
  ApiFailure? failure;

  /// Records what the quantity endpoint was asked to store.
  final List<({int productId, int quantity})> writes = [];
  final List<
    ({int page, String? search, CatalogFilters filters, ProductSort sort})
  >
  reads = [];

  /// The draft each `/filters` request was made for.
  final List<CatalogFilters> facetReads = [];

  /// Set to make the filter-options call fail.
  bool facetsFail = false;

  @override
  Future<ProductPage> fetchProducts({
    required int page,
    int limit = 10,
    String? search,
    CatalogFilters filters = const CatalogFilters(),
    ProductSort sort = ProductSort.initial,
  }) async {
    reads.add((page: page, search: search, filters: filters, sort: sort));
    if (failure != null) throw failure!;
    return ProductPage(
      items: items,
      page: page,
      limit: limit,
      total: items.length,
      totalPages: 1,
      hasNext: false,
    );
  }

  @override
  Future<FilterFacets> fetchFilters(
    CatalogFilters filters, {
    String? search,
  }) async {
    facetReads.add(filters);
    if (facetsFail) throw const ApiFailure('Cannot reach the server.');
    return FilterFacets(
      total: 9 - filters.activeCount(const CatalogFilters()),
      categories: const [
        FacetOption(id: '1001', label: 'Poem', count: 103),
        FacetOption(id: '1016', label: 'Autobiography', count: 8),
      ],
      inStock: 7,
      active: 8,
      inactive: 1,
    );
  }

  /// Every edit the form saved: the book's id and the draft sent.
  final List<({int productId, ProductDraft draft})> updates = [];

  @override
  Future<EditableProduct> fetchForEdit(int productId) async {
    final p = items.firstWhere((p) => p.id == productId);
    return EditableProduct(
      id: p.id,
      isbn: '',
      name: p.name,
      shortDescription: 'Short',
      longDescription: 'Long',
      resourceType: ResourceType.author,
      resourceName: p.author,
      categoryId: 962,
      language: 'BN',
      active: p.isActive,
      pageNumber: 0,
      price: p.price,
      offeredPrice: p.price,
      quantity: p.stock,
      binding: '',
      width: 0,
      height: 0,
      length: 0,
      weight: 0,
      images: const [
        ProductImage(path: '2025/01/a.jpg'),
        ProductImage(path: '2025/01/b.jpg'),
      ],
    );
  }

  @override
  Future<void> updateProduct(int productId, ProductDraft draft) async {
    if (failure != null) throw failure!;
    updates.add((productId: productId, draft: draft));
  }

  @override
  Future<Product> updateQuantity({
    required int productId,
    required int quantity,
  }) async {
    writes.add((productId: productId, quantity: quantity));
    if (failure != null) throw failure!;
    final updated = items
        .firstWhere((p) => p.id == productId)
        .copyWith(stock: quantity);
    items = [for (final p in items) p.id == productId ? updated : p];
    return updated;
  }
}

Future<void> pumpPage(
  WidgetTester tester,
  FakeProductsRepository repository, {
  AuthProvider? auth,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        if (auth != null) ChangeNotifierProvider<AuthProvider>.value(value: auth),
        Provider<ProductsRepository>.value(value: repository),
        Provider<BooksRepository>.value(value: _FakeBooks()),
      ],
      child: MaterialApp(
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        theme: AppTheme.light,
        home: const Scaffold(body: PublishingsPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists the products returned by /v1/products', (tester) async {
    final repository = FakeProductsRepository(
      items: [
        _product(),
        _product(id: 99, name: 'Gitanjali', stock: 0),
      ],
    );
    await pumpPage(tester, repository);

    expect(find.byType(ProductCard), findsNWidgets(2));
    // Twice: the card title, and the generated cover (no image in tests).
    expect(find.text('Baitalik'), findsNWidgets(2));
    expect(find.text('12 in stock'), findsOneWidget);
    expect(find.text('Out of stock'), findsOneWidget);
    expect(repository.reads.single.page, 1);
  });

  testWidgets('the eye icon opens the product details', (tester) async {
    await pumpPage(
      tester,
      FakeProductsRepository(
        items: [
          const Product(
            id: 3244,
            name: 'Baitalik',
            author: 'Rabindranath Tagore',
            code: 'BK-3244',
            price: 250,
            stock: 12,
            isActive: true,
            isbn: '9788126',
            language: 'Bengali',
            pageCount: 220,
            offeredPrice: 200,
            description: 'A collection of essays.',
          ),
        ],
      ),
    );

    await tester.tap(find.byTooltip('View details'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailsDialog), findsOneWidget);
    expect(find.text('9788126'), findsOneWidget);
    expect(find.text('Bengali'), findsOneWidget);
    expect(find.text('220'), findsOneWidget);
    expect(find.text('₹200.00'), findsOneWidget); // offered price
    expect(find.text('A collection of essays.'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailsDialog), findsNothing);
  });

  Future<void> openEdit(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Edit book'));
    await tester.pumpAndSettle();
  }

  Finder quantityField() => find.byWidgetPredicate(
    (w) => w is AppTextField && w.hintText == 'e.g. 25 (or -5 to remove)',
  );

  /// The edit form is a lazy ListView: scroll until [target] is built.
  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find
          .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
          .first,
    );
    await tester.ensureVisible(target.first);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await reveal(tester, find.text('SAVE CHANGES'));
    await tester.tap(find.text('SAVE CHANGES'));
    await tester.pumpAndSettle();
  }

  testWidgets('the pencil opens the full edit form, pre-filled', (
    tester,
  ) async {
    await pumpPage(tester, FakeProductsRepository());
    await openEdit(tester);

    expect(find.text('Edit book'), findsOneWidget);
    expect(find.text('Baitalik'), findsWidgets);
    await reveal(tester, find.text('CURRENT QUANTITY'));
    expect(find.text('CURRENT QUANTITY'), findsOneWidget);
    expect(find.text('12'), findsWidgets); // the old quantity, read-only
    expect(find.text('QUANTITY TO ADD'), findsOneWidget);
    await reveal(tester, find.text('SAVE CHANGES'));
    expect(find.text('SAVE CHANGES'), findsOneWidget);
  });

  testWidgets('adding to stock previews and saves the combined total', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await reveal(tester, quantityField());
    await tester.enterText(quantityField(), '25');
    await tester.pumpAndSettle();
    expect(find.text('37'), findsOneWidget); // 12 + 25, before saving

    await save(tester);

    expect(repository.updates.single.productId, 3244);
    expect(repository.updates.single.draft.quantity, 37);
    expect(repository.updates.single.draft.images, isEmpty); // keeps pictures
    expect(find.text('Baitalik updated.'), findsOneWidget);
  });

  testWidgets('saved pictures are kept unless deleted with the x', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await reveal(tester, find.textContaining('Tap × to delete'));
    expect(find.byKey(const Key('delete-saved-image')), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('delete-saved-image')).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete-saved-image')), findsOneWidget);

    await save(tester);

    expect(repository.updates.single.draft.keepImages, ['2025/01/b.jpg']);
    expect(repository.updates.single.draft.images, isEmpty);
  });

  testWidgets('deleting every picture without adding one is refused', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await reveal(tester, find.textContaining('Tap × to delete'));
    await tester.tap(find.byKey(const Key('delete-saved-image')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-saved-image')).first);
    await tester.pumpAndSettle();
    await save(tester);

    expect(repository.updates, isEmpty);
    expect(find.text('A book needs at least one picture.'), findsOneWidget);
  });

  testWidgets('editing without touching the quantity keeps it', (tester) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await save(tester);

    expect(repository.updates.single.draft.quantity, 12);
  });

  testWidgets('a negative addition is allowed while the total stays valid', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await reveal(tester, quantityField());
    await tester.enterText(quantityField(), '-5');
    await save(tester);

    expect(repository.updates.single.draft.quantity, 7);
  });

  testWidgets('a total below zero is refused before any request', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    await reveal(tester, quantityField());
    await tester.enterText(quantityField(), '-50');
    await save(tester);

    expect(find.text('That would leave stock below zero'), findsOneWidget);
    expect(repository.updates, isEmpty);
  });

  testWidgets('a failed save shows the message and keeps the form open', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);
    await openEdit(tester);

    repository.failure = const ApiFailure(
      'The product catalogue is temporarily unavailable.',
      errorCode: 'CATALOGUE_UNAVAILABLE',
      statusCode: 503,
    );
    await reveal(tester, quantityField());
    await tester.enterText(quantityField(), '5');
    await save(tester);

    expect(
      find.text('The product catalogue is temporarily unavailable.'),
      findsOneWidget,
    );
    expect(find.text('Edit book'), findsOneWidget); // still open
  });

  testWidgets('a failed load offers a retry', (tester) async {
    final repository = FakeProductsRepository(
      failure: const ApiFailure('Cannot reach the server.'),
    );
    await pumpPage(tester, repository);

    expect(find.text('Cannot reach the server.'), findsOneWidget);

    repository.failure = null;
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductCard), findsOneWidget);
  });

  testWidgets('the filter overlay is live, and applying refetches', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);

    Finder inPanel(String text) => find.descendant(
      of: find.byType(FilterPanelFrame),
      matching: find.text(text),
    );

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    // The options and counts are the publisher's own, from /products/filters.
    expect(inPanel('Poem · 103'), findsOneWidget);
    expect(inPanel('Autobiography · 8'), findsOneWidget);
    expect(inPanel('Active · 8'), findsOneWidget);

    await tester.tap(inPanel('Inactive · 1'));
    await tester.tap(find.byType(Switch));
    await tester.tap(inPanel('Poem · 103'));
    await tester.pumpAndSettle();

    // Each change asked the server what the selection leaves.
    final asked = repository.facetReads.last;
    expect(asked.isActive, isFalse);
    expect(asked.inStockOnly, isTrue);
    expect(asked.categories.single.id, '1001');

    await tester.tap(inPanel('SHOW 6 BOOKS'));
    await tester.pumpAndSettle();

    final filters = repository.reads.last.filters;
    expect(filters.isActive, isFalse);
    expect(filters.inStockOnly, isTrue);
    expect(filters.categories.single.id, '1001');
    expect(repository.reads.last.page, 1);
    expect(find.text('3'), findsOneWidget); // the filter badge
  });

  testWidgets('the sort overlay refetches, and Clear resets it', (
    tester,
  ) async {
    final repository = FakeProductsRepository();
    await pumpPage(tester, repository);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Price: low to high'));
    await tester.pumpAndSettle();
    expect(repository.reads.last.sort, ProductSort.priceLow);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CLEAR'));
    await tester.pumpAndSettle();
    expect(repository.reads.last.sort, ProductSort.initial);
  });

  testWidgets('a failed options load says so, and the list is unaffected', (
    tester,
  ) async {
    final repository = FakeProductsRepository()..facetsFail = true;
    await pumpPage(tester, repository);

    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();

    expect(find.text("Filter options couldn't be loaded."), findsOneWidget);
    expect(find.byType(ProductCard), findsOneWidget);
  });

  group('the bin — ask thinkerslane to delete a publishing', () {
    testWidgets('asks first, then files the request and the book stays listed', (
      tester,
    ) async {
      final repository = FakeProductsRepository();
      await pumpPage(tester, repository);

      await tester.tap(find.byKey(const Key('delete-product')));
      await tester.pumpAndSettle();
      expect(find.text('Ask thinkerslane to delete?'), findsOneWidget);
      expect(repository.deleteRequests, isEmpty, reason: 'nothing before confirming');

      await tester.tap(find.byKey(const Key('confirm-delete-product')));
      await tester.pumpAndSettle();

      expect(repository.deleteRequests, [3244]);
      expect(find.byType(ProductCard), findsOneWidget, reason: 'thinkerslane decides');
      expect(
        find.textContaining('was sent to thinkerslane'),
        findsOneWidget,
      );
    });

    testWidgets('Cancel sends nothing', (tester) async {
      final repository = FakeProductsRepository();
      await pumpPage(tester, repository);

      await tester.tap(find.byKey(const Key('delete-product')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(repository.deleteRequests, isEmpty);
      expect(find.text('Ask thinkerslane to delete?'), findsNothing);
    });

    testWidgets('a refusal is shown and nothing changes', (tester) async {
      final repository = FakeProductsRepository()
        ..deleteFailure = const ApiFailure(
          'That product is no longer available.',
          errorCode: 'PRODUCT_NOT_FOUND',
          statusCode: 404,
        );
      await pumpPage(tester, repository);

      await tester.tap(find.byKey(const Key('delete-product')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-product')));
      await tester.pumpAndSettle();

      expect(find.text('That product is no longer available.'), findsOneWidget);
      expect(find.byType(ProductCard), findsOneWidget);
    });

    testWidgets('a team member has no bin', (tester) async {
      final auth = AuthProvider(AuthAs(member: true));
      await auth.bootstrap();
      await pumpPage(tester, FakeProductsRepository(), auth: auth);

      expect(find.byKey(const Key('delete-product')), findsNothing);
      expect(find.byTooltip('Edit book'), findsOneWidget);
    });

    testWidgets('the owner has it, and three icons fit a narrow phone', (
      tester,
    ) async {
      final auth = AuthProvider(AuthAs());
      await auth.bootstrap();
      await pumpPage(tester, FakeProductsRepository(), auth: auth);
      tester.view.physicalSize = const Size(320 * 3, 1400 * 3);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('delete-product')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
