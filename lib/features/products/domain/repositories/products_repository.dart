import 'package:bookslane_app/core/filters/catalog_filters.dart';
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

  /// Adds a book to the signed-in publisher's imprint in thinkerslane and
  /// returns its id.
  Future<int> createProduct(ProductDraft draft);
}
