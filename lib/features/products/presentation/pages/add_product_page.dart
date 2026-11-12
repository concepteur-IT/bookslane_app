import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_images_field.dart';

/// The form for adding a product to thinkerslane.
///
/// Collects the basic information, pricing, attributes and 1–3 images. The
/// SEO fields are not asked for — [ProductDraft.toPayload] derives them. On a
/// valid submit it awaits [onSubmit] (the caller sends it to app-api) and pops
/// with the [ProductDraft]. If [onSubmit] throws the form stays as it was.
class AddProductPage extends StatefulWidget {
  const AddProductPage({
    super.key,
    required this.loadCategories,
    this.onSubmit,
    this.imagePicker,
  });

  final Future<List<BookCategory>> Function() loadCategories;
  final Future<void> Function(ProductDraft draft)? onSubmit;

  /// Test seam for [ProductImagesField].
  final Future<XFile?> Function(ImageSource source)? imagePicker;

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final _formKey = GlobalKey<FormState>();

  final _isbn = TextEditingController();
  final _name = TextEditingController();
  final _shortDescription = TextEditingController();
  final _longDescription = TextEditingController();
  final _resourceName = TextEditingController();
  final _price = TextEditingController();
  final _offeredPrice = TextEditingController();
  final _quantity = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _length = TextEditingController();
  final _weight = TextEditingController();
  final _pageNumber = TextEditingController();

  ResourceType _resourceType = ResourceType.author;
  BookLanguage _language = BookLanguage.english;
  BookCategory? _category;
  BookBinding? _binding;
  bool _active = true;
  List<XFile> _images = const [];

  List<BookCategory> _categories = const [];
  bool _loadingCategories = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    widget
        .loadCategories()
        .then((value) {
          if (mounted) setState(() => _categories = value);
        })
        .catchError((_) {})
        .whenComplete(() {
          if (mounted) setState(() => _loadingCategories = false);
        });
  }

  @override
  void dispose() {
    for (final c in [
      _isbn,
      _name,
      _shortDescription,
      _longDescription,
      _resourceName,
      _price,
      _offeredPrice,
      _quantity,
      _width,
      _height,
      _length,
      _weight,
      _pageNumber,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---- Validation ----------------------------------------------------------

  String? _required(String? v, String what) =>
      (v ?? '').trim().isEmpty ? 'Please enter $what' : null;

  String? _validateIsbn(String? v) {
    final digits = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (digits.isEmpty) return null; // optional
    if (!RegExp(r'^(\d{13}|\d{9}[\dXx])$').hasMatch(digits)) {
      return 'ISBN must be 10 or 13 digits';
    }
    return null;
  }

  String? _validatePrice(String? v) {
    final price = double.tryParse((v ?? '').trim());
    if (price == null) return 'Enter a price like 200';
    if (price <= 0) return 'Price must be greater than zero';
    return null;
  }

  String? _validateOffered(String? v) {
    final offered = double.tryParse((v ?? '').trim());
    if (offered == null) return 'Enter the selling price';
    if (offered <= 0) return 'Must be greater than zero';
    final price = double.tryParse(_price.text.trim());
    if (price != null && offered > price) {
      return 'Cannot be more than the price';
    }
    return null;
  }

  String? _validateQuantity(String? v) {
    final q = int.tryParse((v ?? '').trim());
    if (q == null) return 'Enter a whole number';
    if (q < 0) return 'Cannot be negative';
    return null;
  }

  String? _validateOptionalNumber(String? v) {
    final raw = (v ?? '').trim();
    if (raw.isEmpty) return null;
    final n = double.tryParse(raw);
    if (n == null) return 'Enter a number';
    if (n < 0) return 'Cannot be negative';
    return null;
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  // ---- Submit --------------------------------------------------------------

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      AppToast.error(context, 'Please fix the highlighted fields.');
      return;
    }

    final draft = ProductDraft(
      isbn: _isbn.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase(),
      name: _name.text.trim(),
      shortDescription: _shortDescription.text.trim(),
      longDescription: _longDescription.text.trim(),
      pageNumber: int.tryParse(_pageNumber.text.trim()) ?? 0,
      active: _active,
      resourceName: _resourceName.text.trim(),
      resourceType: _resourceType,
      categoryId: _category!.id,
      language: _language.code.toUpperCase(),
      price: double.parse(_price.text.trim()),
      offeredPrice: double.parse(_offeredPrice.text.trim()),
      quantity: int.parse(_quantity.text.trim()),
      width: _num(_width),
      height: _num(_height),
      length: _num(_length),
      weight: _num(_weight),
      binding: _binding?.value ?? '',
      images: _images,
    );

    setState(() => _submitting = true);
    try {
      await widget.onSubmit?.call(draft);
      if (mounted) Navigator.of(context).pop(draft);
    } catch (_) {
      // The caller reports the failure; the form stays as it was.
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ---- UI ------------------------------------------------------------------

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.md),
    child: Text(title, style: AppTypography.titleLarge),
  );

  Widget _field(String label, Widget field, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.fieldGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, isRequired: required),
        const SizedBox(height: AppSpacing.labelGap),
        field,
      ],
    ),
  );

  List<TextInputFormatter> get _decimal => [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      appBar: InnerPageAppBar(
        title: 'Add book',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Text(
                'Fields marked * are required.',
                style: AppTypography.bodyMedium,
              ),

              _section('Basic information'),
              _field(
                'ISBN',
                AppTextField(
                  controller: _isbn,
                  hintText: '9788193390464',
                  prefixIcon: Icons.qr_code_2_rounded,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  validator: _validateIsbn,
                ),
              ),
              _field(
                'Name',
                AppTextField(
                  controller: _name,
                  hintText: 'Book title',
                  prefixIcon: Icons.menu_book_outlined,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => _required(v, 'the name'),
                ),
                required: true,
              ),
              _field(
                'Short description',
                AppTextField(
                  controller: _shortDescription,
                  hintText: 'One or two lines',
                  prefixIcon: Icons.short_text_rounded,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              _field(
                'Long description',
                AppTextField(
                  controller: _longDescription,
                  hintText: 'About the book',
                  prefixIcon: Icons.notes_rounded,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              _field(
                'Resource type',
                AppDropdownField<ResourceType>(
                  value: _resourceType,
                  items: ResourceType.values,
                  labelBuilder: (t) => t.label,
                  hintText: 'Select',
                  prefixIcon: Icons.badge_outlined,
                  onChanged: (v) =>
                      setState(() => _resourceType = v ?? _resourceType),
                ),
                required: true,
              ),
              _field(
                'Resource name',
                AppTextField(
                  controller: _resourceName,
                  hintText: 'Dr. Vibha Manoj Sharma',
                  prefixIcon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: (v) => _required(v, 'the name'),
                ),
                required: true,
              ),
              _field(
                'Category',
                AppDropdownField<BookCategory>(
                  value: _category,
                  items: _categories,
                  labelBuilder: (c) => c.label,
                  hintText: _loadingCategories
                      ? 'Loading categories…'
                      : 'Select a category',
                  prefixIcon: Icons.category_outlined,
                  enabled: !_loadingCategories,
                  onChanged: (v) => setState(() => _category = v),
                  validator: (v) =>
                      v == null ? 'Please select a category' : null,
                ),
                required: true,
              ),
              _field(
                'Language',
                AppDropdownField<BookLanguage>(
                  value: _language,
                  items: BookLanguage.values,
                  labelBuilder: (l) => l.label,
                  hintText: 'Select',
                  prefixIcon: Icons.translate_rounded,
                  onChanged: (v) => setState(() => _language = v ?? _language),
                ),
                required: true,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Active', style: AppTypography.bodyLarge),
                subtitle: Text(
                  'Inactive products are hidden from buyers.',
                  style: AppTypography.caption,
                ),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),

              _section('Pricing'),
              _field(
                'Price (₹)',
                AppTextField(
                  controller: _price,
                  hintText: '200',
                  prefixIcon: Icons.currency_rupee_rounded,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: _decimal,
                  textInputAction: TextInputAction.next,
                  validator: _validatePrice,
                ),
                required: true,
              ),
              _field(
                'Offered price (₹)',
                AppTextField(
                  controller: _offeredPrice,
                  hintText: '100',
                  prefixIcon: Icons.sell_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: _decimal,
                  textInputAction: TextInputAction.next,
                  validator: _validateOffered,
                ),
                required: true,
              ),

              _section('Attributes'),
              _field(
                'Quantity',
                AppTextField(
                  controller: _quantity,
                  hintText: '20',
                  prefixIcon: Icons.inventory_2_outlined,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                  validator: _validateQuantity,
                ),
                required: true,
              ),
              _field(
                'Pages',
                AppTextField(
                  controller: _pageNumber,
                  hintText: 'Optional',
                  prefixIcon: Icons.auto_stories_outlined,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.next,
                ),
              ),
              _field(
                'Binding',
                AppDropdownField<BookBinding>(
                  value: _binding,
                  items: BookBinding.values,
                  labelBuilder: (b) => b.label,
                  hintText: 'Optional',
                  prefixIcon: Icons.bookmark_border_rounded,
                  onChanged: (v) => setState(() => _binding = v),
                ),
              ),
              for (final (label, controller, icon) in [
                ('Width (cm)', _width, Icons.swap_horiz_rounded),
                ('Height (cm)', _height, Icons.swap_vert_rounded),
                ('Length (cm)', _length, Icons.straighten_rounded),
                ('Weight (g)', _weight, Icons.scale_outlined),
              ])
                _field(
                  label,
                  AppTextField(
                    controller: controller,
                    hintText: 'Optional',
                    prefixIcon: icon,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: _decimal,
                    textInputAction: TextInputAction.next,
                    validator: _validateOptionalNumber,
                  ),
                ),

              _section('Images'),
              ProductImagesField(
                picker: widget.imagePicker,
                onChanged: (files) => _images = files,
              ),

              const SizedBox(height: AppSpacing.xl),
              CtaButton(
                label: 'ADD BOOK',
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
