import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';

/// One of the publisher's books with every field the edit form pre-fills —
/// what `GET /v1/products/:id` returns. [Product] is the trimmed list view;
/// this is the full record.
class EditableProduct {
  const EditableProduct({
    required this.id,
    required this.isbn,
    required this.name,
    required this.shortDescription,
    required this.longDescription,
    required this.resourceType,
    required this.resourceName,
    required this.categoryId,
    required this.language,
    required this.active,
    required this.pageNumber,
    required this.price,
    required this.offeredPrice,
    required this.quantity,
    required this.binding,
    required this.width,
    required this.height,
    required this.length,
    required this.weight,
    this.subCategoryId,
    this.imageUrl,
    this.images = const [],
  });

  final int id;
  final String isbn;
  final String name;
  final String shortDescription;
  final String longDescription;
  final ResourceType resourceType;
  final String resourceName;
  final int categoryId;
  final int? subCategoryId;

  /// 'EN', 'BN', … as thinkerslane stores it.
  final String language;
  final bool active;
  final int pageNumber;
  final double price;
  final double offeredPrice;

  /// Units on hand now.
  final int quantity;
  final String binding;
  final double width;
  final double height;
  final double length;
  final double weight;

  /// The current cover, when MEDIA_BASE_URL lets the API build one.
  final String? imageUrl;

  /// Every picture the book has, cover first.
  final List<ProductImage> images;
}

/// A picture already saved on the book. [path] identifies it to the API
/// (`keep_images`); [url] is where to show it from, when one can be built.
class ProductImage {
  const ProductImage({required this.path, this.url});

  final String path;
  final String? url;
}
