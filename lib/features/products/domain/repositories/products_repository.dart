import 'package:bookslane_app/core/filters/catalog_filters.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';

/// The publisher's catalogue, stated without reference to HTTP or JSON.
///
/// Every method throws [ApiFailure] and nothing else.
abstract interface class ProductsRepository {
  /// One page of the signed-in publisher's products.
  Future<ProductPage> fetchProducts({
    required int page,
    int limit,
    String? search,
    CatalogFilters filters,
    ProductSort sort,
  });

  /// What the My Publishings filter panel can offer if the user keeps
  /// [filters] and the current [search]: counts per option and the total they
  /// would leave.
  Future<FilterFacets> fetchFilters(CatalogFilters filters, {String? search});

  /// Sets a product's stock to [quantity] and returns the updated product.
  ///
  /// [quantity] is the **new total**, not an amount to add — the API replaces
  /// the stored value, and the legacy thinkerslane quantity column with it.
  Future<Product> updateQuantity({
    required int productId,
    required int quantity,
  });

  /// What public book databases know about [isbn] (any ISBN-10/13 form), to
  /// prefill the Add/Edit Book form after a scan. `found: false` is a normal
  /// answer, not an error.
  Future<IsbnLookup> lookupIsbn(String isbn);

  /// Adds a book to the signed-in publisher's imprint in thinkerslane and
  /// returns its id.
  Future<int> createProduct(ProductDraft draft);

  /// One of the publisher's books with every editable field.
  Future<EditableProduct> fetchForEdit(int productId);

  /// Asks thinkerslane to delete a book. Thinkerslane's admin approves or
  /// rejects it, so the book is still listed afterwards.
  Future<void> requestDelete(int productId);

  /// Saves an edit. [draft] has every field; its `images` are empty to keep
  /// the current pictures, or 1–3 files to replace them.
  Future<void> updateProduct(int productId, ProductDraft draft);
}
