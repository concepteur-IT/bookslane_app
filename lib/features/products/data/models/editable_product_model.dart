import 'package:bookslane_app/features/products/data/models/product_model.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';

/// Wire format of app-api's `EditableProductDto`. Tolerant for the same reason
/// as [ProductModel]: legacy rows mix numbers and numeric strings.
class EditableProductModel {
  const EditableProductModel._();

  static EditableProduct fromJson(Map<String, dynamic> json) {
    final type = ProductModel.asString(json['resource_type']);
    final sub = ProductModel.asInt(json['sub_category']);
    final image = json['image_url'];
    final rawImages = json['images'];

    return EditableProduct(
      id: ProductModel.asInt(json['id']),
      isbn: ProductModel.asString(json['isbn']),
      name: ProductModel.asString(json['name']),
      shortDescription: ProductModel.asString(json['short_description']),
      longDescription: ProductModel.asString(json['long_description']),
      resourceType: ResourceType.values.firstWhere(
        (t) => t.value == type,
        orElse: () => ResourceType.author,
      ),
      resourceName: ProductModel.asString(json['resource_name']),
      categoryId: ProductModel.asInt(json['category']),
      subCategoryId: sub > 0 ? sub : null,
      language: ProductModel.asString(json['language']).toUpperCase(),
      active: ProductModel.asInt(json['status']) == 1,
      pageNumber: ProductModel.asInt(json['page_number']),
      price: ProductModel.asDouble(json['price']),
      offeredPrice: ProductModel.asDouble(json['offered_price']),
      quantity: ProductModel.asInt(json['quantity']),
      binding: ProductModel.asString(json['binding']).trim(),
      width: ProductModel.asDouble(json['width']),
      height: ProductModel.asDouble(json['height']),
      length: ProductModel.asDouble(json['length']),
      weight: ProductModel.asDouble(json['weight']),
      imageUrl: image is String && image.isNotEmpty ? image : null,
      images: [
        if (rawImages is List)
          for (final item in rawImages)
            if (item is Map<String, dynamic> &&
                ProductModel.asString(item['path']).isNotEmpty)
              ProductImage(
                path: ProductModel.asString(item['path']),
                url: item['url'] is String && (item['url'] as String).isNotEmpty
                    ? item['url'] as String
                    : null,
              ),
      ],
    );
  }
}
