import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/filters/catalog_filters.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/products/data/models/editable_product_model.dart';
import 'package:bookslane_app/features/products/data/models/product_model.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';

/// Talks to `/v1/products`. Knows about HTTP and JSON, and nothing else.
///
/// Every route is guarded, so every call needs the bearer token that
/// `AuthInterceptor` attaches.
class ProductsRemoteDataSource {
  const ProductsRemoteDataSource({required this.apiClient});

  final ApiClient apiClient;

  static const String _path = '/products';

  Future<ProductPageModel> list({
    required int page,
    required int limit,
    String? search,
    CatalogFilters filters = const CatalogFilters(),
    ProductSort sort = ProductSort.initial,
  }) async {
    final response = await apiClient.dio.get<dynamic>(
      _path,
      queryParameters: <String, dynamic>{
        'page': page,
        'limit': limit,
        'sort': sort.field,
        'order': sort.order,
        // Omitted rather than sent empty: the pipe runs with
        // forbidNonWhitelisted, and an empty search would match nothing.
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        ..._filterQuery(filters),
      },
    );

    return ProductPageModel.fromJson(_asJsonObject(response.data));
  }

  /// What the filter panel can offer if the user keeps [filters] (and the
  /// current [search]) — counts per option, from `GET /v1/products/filters`.
  Future<FilterFacets> filterFacets({
    required CatalogFilters filters,
    String? search,
  }) async {
    final response = await apiClient.dio.get<dynamic>(
      '$_path/filters',
      queryParameters: <String, dynamic>{
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        ..._filterQuery(filters),
      },
    );

    return FilterFacets.fromJson(_asJsonObject(response.data));
  }

  /// The filters My Publishings has: status, stock and category. The list and
  /// the `/filters` endpoint take the same params.
  Map<String, dynamic> _filterQuery(CatalogFilters filters) => filters.toQuery(
    categoryKey: 'category_id',
    statusKey: 'is_active',
    includeLanguages: false,
    includePrice: false,
  );

  /// Sets the product's stock to [quantity] — an absolute value, not a delta —
  /// and returns the updated product.
  Future<ProductModel> updateQuantity({
    required int productId,
    required int quantity,
  }) async {
    final response = await apiClient.dio.patch<dynamic>(
      '$_path/$productId/quantity',
      data: {'quantity': quantity},
    );

    return ProductModel.fromJson(_asJsonObject(response.data));
  }

  /// `POST /v1/products/:id/delete-request` — files the request with thinkerslane.
  Future<void> requestDelete(int productId) async {
    await apiClient.dio.post<dynamic>(ApiEndpoints.productDeleteRequest(productId));
  }

  /// Public book data for an ISBN — `GET /v1/products/isbn/:isbn`.
  Future<IsbnLookup> lookupIsbn(String isbn) async {
    final response = await apiClient.dio.get<dynamic>(
      ApiEndpoints.productIsbn(isbn),
    );
    return IsbnLookup.fromJson(_asJsonObject(response.data));
  }

  /// `POST /v1/products` — multipart: the fields plus 1–3 `images` parts.
  /// Resolves to the new book's thinkerslane id.
  Future<int> create(ProductDraft draft) async {
    final form = FormData();
    draft.toFields().forEach((k, v) => form.fields.add(MapEntry(k, v)));
    for (final file in draft.images) {
      form.files.add(MapEntry('images', await _multipartFor(file)));
    }

    final response = await apiClient.dio.post<dynamic>(_path, data: form);
    final id = _asJsonObject(response.data)['id'];
    if (id is! num) throw const FormatException('Missing product id.');
    return id.toInt();
  }

  /// `GET /v1/products/:id` — the full record the edit form pre-fills.
  Future<EditableProduct> fetchForEdit(int productId) async {
    final response = await apiClient.dio.get<dynamic>('$_path/$productId');
    return EditableProductModel.fromJson(_asJsonObject(response.data));
  }

  /// `PUT /v1/products/:id` — multipart: the fields, plus `images` parts only
  /// when new pictures were chosen (none keeps the current ones).
  Future<void> update(int productId, ProductDraft draft) async {
    final form = FormData();
    draft.toFields().forEach((k, v) => form.fields.add(MapEntry(k, v)));
    final keep = draft.keepImages;
    if (keep != null) {
      form.fields.add(MapEntry('keep_images', jsonEncode(keep)));
    }
    for (final file in draft.images) {
      form.files.add(MapEntry('images', await _multipartFor(file)));
    }

    await apiClient.dio.put<dynamic>('$_path/$productId', data: form);
  }

  Future<MultipartFile> _multipartFor(XFile file) async {
    final mime = file.mimeType;
    final ext = file.name.split('.').last.toLowerCase();
    return MultipartFile.fromBytes(
      await file.readAsBytes(),
      filename: file.name.isEmpty ? 'image.jpg' : file.name,
      contentType: DioMediaType.parse(
        mime != null && mime.isNotEmpty
            ? mime
            : switch (ext) {
                'png' => 'image/png',
                'webp' => 'image/webp',
                _ => 'image/jpeg',
              },
      ),
    );
  }

  Map<String, dynamic> _asJsonObject(Object? body) {
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object from the API.');
    }
    return body;
  }
}
