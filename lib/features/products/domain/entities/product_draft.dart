import 'package:image_picker/image_picker.dart';

/// How the named person relates to the book ("edited_by", "written_by", …).
enum ResourceType {
  author('Author', 'author'),
  editedBy('Edited by', 'edited_by'),
  collectedBy('Collected by', 'collected_by');

  const ResourceType(this.label, this.value);

  final String label;
  final String value;
}

/// A validated Add Product form, ready for thinkerslane's product-create API.
///
/// There is no SEO input: app-api derives it from the name and descriptions.
class ProductDraft {
  const ProductDraft({
    required this.isbn,
    required this.name,
    required this.resourceName,
    required this.resourceType,
    required this.categoryId,
    required this.language,
    required this.price,
    required this.quantity,
    required this.images,
    this.shortDescription = '',
    this.longDescription = '',
    this.pageNumber = 0,
    this.subCategoryId,
    this.active = true,
    this.binding = '',
    this.width = 0,
    this.height = 0,
    this.length = 0,
    this.weight = 0,
    this.keepImages,
  });

  static const int minImages = 1;
  static const int maxImages = 3;

  final String isbn;
  final String name;
  final String shortDescription;
  final String longDescription;

  final int pageNumber;
  final bool active;
  final String resourceName;
  final ResourceType resourceType;
  final int categoryId;
  final int? subCategoryId;
  final String language;
  final double price;
  final int quantity;
  final double width;
  final double height;
  final double length;
  final String binding;
  final double weight;

  /// 1–3 pictures; [images] .first is the cover.
  final List<XFile> images;

  /// Editing only: the saved pictures (their `path`s) that stay. The book ends
  /// up with these plus [images]; anything not listed is deleted. Null leaves
  /// the pictures alone unless [images] replaces them.
  final List<String>? keepImages;

  /// The text fields of the multipart body for `POST /v1/products`. The
  /// pictures travel as separate `images` file parts; the publisher is the
  /// caller's own imprint, chosen by app-api.
  Map<String, String> toFields() => {
    if (isbn.isNotEmpty) 'isbn': isbn,
    'name': name,
    if (shortDescription.isNotEmpty) 'short_description': shortDescription,
    if (longDescription.isNotEmpty) 'long_description': longDescription,
    'resource_type': resourceType.value,
    'resource_name': resourceName,
    'category': '$categoryId',
    if (subCategoryId != null) 'sub_category': '$subCategoryId',
    'language': language,
    'status': active ? '1' : '0',
    'page_number': '$pageNumber',
    // No offered price: the form no longer asks for one. app-api stores 0 for a
    // new book ("no offer", customers pay the price) and leaves an edited
    // book's as it is.
    'price': '$price',
    'quantity': '$quantity',
    'binding': binding,
    'width': '$width',
    'height': '$height',
    'length': '$length',
    'weight': '$weight',
  };
}
