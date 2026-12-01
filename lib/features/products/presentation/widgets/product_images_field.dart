import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';

/// Up to [ProductDraft.maxImages] product pictures, at least
/// [ProductDraft.minImages]. The first is the cover.
class ProductImagesField extends FormField<List<XFile>> {
  ProductImagesField({
    super.key,
    required this.onChanged,
    this.picker,
    this.isRequired = true,
    this.maxImages = ProductDraft.maxImages,
  }) : super(
         initialValue: const [],
         validator: (files) =>
             isRequired && (files ?? const []).length < ProductDraft.minImages
             ? 'Add at least ${ProductDraft.minImages} image'
             : null,
         builder: (state) => _View(state: state as _State),
       );

  final ValueChanged<List<XFile>> onChanged;

  /// False when editing: no pictures chosen keeps the book's current ones.
  final bool isRequired;

  /// How many pictures can still be added; less than the usual three when the
  /// book already keeps some.
  final int maxImages;

  /// Test seam: replaces the gallery/camera picker.
  final Future<XFile?> Function(ImageSource source)? picker;

  @override
  FormFieldState<List<XFile>> createState() => _State();
}

class _State extends FormFieldState<List<XFile>> {
  final _picker = ImagePicker();

  @override
  ProductImagesField get widget => super.widget as ProductImagesField;

  List<XFile> get files => value ?? const [];

  void _set(List<XFile> next) {
    didChange(next);
    widget.onChanged(next);
  }

  Future<void> add() async {
    if (files.length >= widget.maxImages) return;
    FocusScope.of(context).unfocus();

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.sheetBackground,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.sm),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(
                'Choose from gallery',
                style: AppTypography.bodyLarge,
              ),
              onTap: () => Navigator.pop(sheet, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text('Take a photo', style: AppTypography.bodyLarge),
              onTap: () => Navigator.pop(sheet, ImageSource.camera),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final file = widget.picker != null
          ? await widget.picker!(source)
          : await _picker.pickImage(
              source: source,
              maxWidth: 1600,
              imageQuality: 85,
            );
      if (file == null) return;
      // The test seam returns canned files; skip the native crop screen.
      final cropped = widget.picker != null ? file : await _crop(file);
      // Backing out of the cropper cancels the add.
      if (cropped == null) return;
      _set([...files, cropped]);
    } on Exception catch (_) {
      if (mounted) AppToast.error(context, 'Could not open the image picker.');
    }
  }

  /// Native crop screen, free-form with common ratios. Returns null if the
  /// user cancels.
  Future<XFile?> _crop(XFile file) async {
    final result = await ImageCropper().cropImage(
      sourcePath: file.path,
      maxWidth: 1600,
      maxHeight: 1600,
      compressQuality: 85,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop picture',
          toolbarColor: AppColors.ctaBackground,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.ctaBackground,
          lockAspectRatio: false,
        ),
        IOSUiSettings(title: 'Crop picture'),
      ],
    );
    return result == null ? null : XFile(result.path);
  }

  void remove(int index) => _set([...files]..removeAt(index));
}

class _View extends StatelessWidget {
  const _View({required this.state});

  final _State state;

  @override
  Widget build(BuildContext context) {
    final files = state.files;
    final canAdd = files.length < state.widget.maxImages;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (var i = 0; i < files.length; i++)
              _Thumb(
                file: files[i],
                isCover: i == 0,
                onRemove: () => state.remove(i),
              ),
            if (canAdd)
              InkWell(
                key: const Key('add-image'),
                onTap: state.add,
                borderRadius: AppRadius.mdAll,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppColors.inputBackground,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(
                      color: state.hasError
                          ? AppColors.inputBorderError
                          : AppColors.inputBorder,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        color: AppColors.inputPrefixIcon,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text('Add', style: AppTypography.link),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: state.hasError
              ? Text(
                  state.errorText!,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.errorText,
                  ),
                )
              : Text(
                  '${files.length}/${state.widget.maxImages} new · first image is the cover',
                  style: AppTypography.caption,
                ),
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.file,
    required this.isCover,
    required this.onRemove,
  });

  final XFile file;
  final bool isCover;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: FutureBuilder<Uint8List>(
              future: file.readAsBytes(),
              builder: (_, snap) => snap.data == null
                  ? Container(color: AppColors.dividerColor)
                  : Image.memory(
                      snap.data!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Container(color: AppColors.dividerColor),
                    ),
            ),
          ),
          if (isCover)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'COVER',
                  style: AppTypography.caption.copyWith(
                    color: Colors.white,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 2,
            top: 2,
            child: InkWell(
              onTap: onRemove,
              child: const CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A picture the book already has, with a × to delete it.
class SavedImageThumb extends StatelessWidget {
  const SavedImageThumb({
    super.key,
    required this.image,
    required this.isCover,
    required this.onDelete,
  });

  final ProductImage image;
  final bool isCover;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final url = image.url;
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: url == null
                ? Container(color: AppColors.dividerColor)
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Container(color: AppColors.dividerColor),
                  ),
          ),
          if (isCover)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'COVER',
                  style: AppTypography.caption.copyWith(
                    color: Colors.white,
                    fontSize: 9,
                  ),
                ),
              ),
            ),
          Positioned(
            right: 2,
            top: 2,
            child: InkWell(
              key: const Key('delete-saved-image'),
              onTap: onDelete,
              child: const CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
