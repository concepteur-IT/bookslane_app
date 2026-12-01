import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_images_field.dart';
import 'package:bookslane_app/features/products/presentation/widgets/update_quantity_sheet.dart';

/// The form for adding a product to thinkerslane.
///
/// Collects the basic information, pricing, attributes and 1–3 images. The
/// SEO fields are not asked for — [ProductDraft.toPayload] derives them. On a
/// valid submit it awaits [onSubmit] (the caller sends it to app-api) and pops
/// with the [ProductDraft]. If [onSubmit] throws the form stays as it was.
///
/// Given an [initial] book it becomes the Edit form: every field is pre-filled,
/// the pictures are optional (none chosen keeps the current ones), and the
/// quantity shows what is on hand now with a "quantity to add" entry.
class AddProductPage extends StatefulWidget {
  const AddProductPage({
    super.key,
    required this.loadCategories,
    this.onSubmit,
    this.imagePicker,
    this.initial,
  });

  final Future<List<BookCategory>> Function() loadCategories;
  final Future<void> Function(ProductDraft draft)? onSubmit;

  /// The book being edited; null when adding.
  final EditableProduct? initial;

  /// Test seam for [ProductImagesField].
  final Future<XFile?> Function(ImageSource source)? imagePicker;

  @override
  State<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends State<AddProductPage> {
  final _formKey = GlobalKey<FormState>();

  final _isbn = TextEditingController();
  final _name = TextEditingController();

  /// The descriptions are HTML from the rich-text editors, as thinkerslane
  /// stores them; empty when nothing was written.
  String _shortHtml = '';
  String _longHtml = '';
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

  /// Edit mode: the saved pictures not yet deleted. Deleting only takes effect
  /// when the form is saved.
  late List<ProductImage> _kept = List.of(widget.initial?.images ?? const []);

  List<BookCategory> _categories = const [];
  bool _loadingCategories = true;
  bool _submitting = false;

  /// Set once the user picks from the dropdown, so an untouched value that the
  /// dropdown can't represent (an older book's binding, say) is sent back as is.
  bool _languageTouched = false;
  bool _bindingTouched = false;

  EditableProduct? get _initial => widget.initial;
  bool get _isEdit => _initial != null;

  @override
  void initState() {
    super.initState();
    _prefill();
    // The "new total" preview follows what is typed.
    if (_isEdit) _quantity.addListener(() => setState(() {}));
    widget
        .loadCategories()
        .then((value) {
          if (!mounted) return;
          setState(() {
            _categories = value;
            final wanted = _initial?.categoryId;
            if (wanted != null) {
              for (final c in value) {
                if (c.id == wanted) _category = c;
              }
            }
          });
        })
        .catchError((_) {})
        .whenComplete(() {
          if (mounted) setState(() => _loadingCategories = false);
        });
  }

  void _prefill() {
    final book = _initial;
    if (book == null) return;

    _isbn.text = book.isbn;
    _name.text = book.name;
    _shortHtml = book.shortDescription;
    _longHtml = book.longDescription;
    _resourceName.text = book.resourceName;
    _price.text = _plain(book.price);
    _offeredPrice.text = _plain(book.offeredPrice);
    _width.text = book.width > 0 ? _plain(book.width) : '';
    _height.text = book.height > 0 ? _plain(book.height) : '';
    _length.text = book.length > 0 ? _plain(book.length) : '';
    _weight.text = book.weight > 0 ? _plain(book.weight) : '';
    _pageNumber.text = book.pageNumber > 0 ? '${book.pageNumber}' : '';
    _resourceType = book.resourceType;
    _active = book.active;
    _language = BookLanguage.fromCode(book.language.toLowerCase()) ?? _language;
    _binding = BookBinding.fromValue(book.binding.toLowerCase());
  }

  /// 360.0 -> "360", 14.6 -> "14.6".
  String _plain(double v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

  @override
  void dispose() {
    for (final c in [
      _isbn,
      _name,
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

  /// app-api caps quantity at 100000.
  static const int _maxQuantity = 100000;

  /// Edit mode: what the user typed is an amount to add (blank = no change).
  int get _addition => int.tryParse(_quantity.text.trim()) ?? 0;
  int get _newTotal => (_initial?.quantity ?? 0) + _addition;

  String? _validateAddition(String? v) {
    final raw = (v ?? '').trim();
    if (raw.isEmpty) return null;
    final addition = int.tryParse(raw);
    if (addition == null) return 'Enter a whole number';
    final total = (_initial?.quantity ?? 0) + addition;
    if (total < 0) return 'That would leave stock below zero';
    if (total > _maxQuantity) return 'Total cannot exceed $_maxQuantity';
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

    // The API's limits, which count the HTML tags too.
    if (_shortHtml.length > 1000) {
      AppToast.error(context, 'The short description is too long.');
      return;
    }
    if (_longHtml.length > 20000) {
      AppToast.error(context, 'The long description is too long.');
      return;
    }

    if (_isEdit && _kept.isEmpty && _images.isEmpty) {
      AppToast.error(context, 'A book needs at least one picture.');
      return;
    }

    final category = _category;
    if (category == null) {
      AppToast.error(context, 'Please select a category.');
      return;
    }

    final draft = ProductDraft(
      isbn: _isbn.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase(),
      name: _name.text.trim(),
      shortDescription: _shortHtml,
      longDescription: _longHtml,
      pageNumber: int.tryParse(_pageNumber.text.trim()) ?? 0,
      active: _active,
      resourceName: _resourceName.text.trim(),
      resourceType: _resourceType,
      categoryId: category.id,
      subCategoryId: _initial?.subCategoryId,
      language: !_languageTouched && _isEdit
          ? _initial!.language
          : _language.code.toUpperCase(),
      price: double.parse(_price.text.trim()),
      offeredPrice: double.parse(_offeredPrice.text.trim()),
      quantity: _isEdit ? _newTotal : int.parse(_quantity.text.trim()),
      width: _num(_width),
      height: _num(_height),
      length: _num(_length),
      weight: _num(_weight),
      binding: !_bindingTouched && _isEdit
          ? _initial!.binding
          : _binding?.value ?? '',
      images: _images,
      keepImages: _isEdit ? [for (final i in _kept) i.path] : null,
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
        title: _isEdit ? 'Edit book' : 'Add book',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          // Every field must exist for Form.validate() to see it: a lazy
          // ListView drops off-screen fields, so a skipped required one (the
          // category) would slip through. Build the whole form up front.
          child: ListView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(100000),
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
                HtmlEditorField(
                  key: const Key('short-description'),
                  initialHtml: _shortHtml,
                  hintText: 'One or two lines',
                  minHeight: 80,
                  enabled: !_submitting,
                  onChanged: (html) => _shortHtml = html,
                ),
              ),
              _field(
                'Long description',
                HtmlEditorField(
                  key: const Key('long-description'),
                  initialHtml: _longHtml,
                  hintText: 'About the book',
                  minHeight: 160,
                  enabled: !_submitting,
                  onChanged: (html) => _longHtml = html,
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
                  onChanged: (v) => setState(() {
                    _language = v ?? _language;
                    _languageTouched = true;
                  }),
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
              if (_isEdit) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.fieldGap),
                  child: QuantityReadOnlyRow(
                    label: 'CURRENT QUANTITY',
                    value: '${_initial!.quantity}',
                  ),
                ),
                _field(
                  'QUANTITY TO ADD',
                  AppTextField(
                    controller: _quantity,
                    hintText: 'e.g. 25 (or -5 to remove)',
                    prefixIcon: Icons.add_rounded,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                    ),
                    // Digits and a leading minus: removing stock is the same form.
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                    ],
                    textInputAction: TextInputAction.next,
                    validator: _validateAddition,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.fieldGap),
                  child: QuantityTotalPreview(
                    total: _newTotal,
                    isValid: _newTotal >= 0 && _newTotal <= _maxQuantity,
                  ),
                ),
              ] else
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
                  hintText: _isEdit && _initial!.binding.isNotEmpty
                      ? _initial!.binding
                      : 'Optional',
                  prefixIcon: Icons.bookmark_border_rounded,
                  onChanged: (v) => setState(() {
                    _binding = v;
                    _bindingTouched = true;
                  }),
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
              if (_isEdit && _kept.isNotEmpty) ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (var i = 0; i < _kept.length; i++)
                      SavedImageThumb(
                        key: ValueKey(_kept[i].path),
                        image: _kept[i],
                        isCover: i == 0,
                        onDelete: () =>
                            setState(() => _kept = [..._kept]..removeAt(i)),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Tap × to delete a saved picture. It is removed when you save.',
                  style: AppTypography.caption,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              ProductImagesField(
                picker: widget.imagePicker,
                isRequired: !_isEdit,
                maxImages: _isEdit
                    ? (ProductDraft.maxImages - _kept.length).clamp(
                        0,
                        ProductDraft.maxImages,
                      )
                    : ProductDraft.maxImages,
                onChanged: (files) => _images = files,
              ),

              const SizedBox(height: AppSpacing.xl),
              CtaButton(
                label: _isEdit ? 'SAVE CHANGES' : 'ADD BOOK',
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
