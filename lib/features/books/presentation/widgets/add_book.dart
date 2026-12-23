import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/books/domain/entities/book.dart';
import 'package:bookslane_app/features/books/domain/entities/book_detail.dart';
import 'package:bookslane_app/features/books/domain/entities/book_draft.dart';
import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/books/domain/entities/isbn_lookup.dart';
import 'package:bookslane_app/features/books/domain/isbn.dart';
import 'package:bookslane_app/features/books/domain/isbn_autofill.dart';
import 'package:bookslane_app/features/books/presentation/pages/isbn_scanner_page.dart';

/// The Add/Edit Book form.
///
/// Owns its own input state plus the in-flight request: once every field
/// validates it calls [onSubmit] with the finished [BookDraft] and awaits it,
/// showing a spinner on the button meanwhile. What [onSubmit] actually does —
/// the API call, updating a list, showing a toast on failure — is the
/// caller's business; the form only knows whether that future succeeded.
///
/// [initial] switches it from Add to Edit: fields prefill from it, a picked
/// cover is optional (leaving it alone keeps the current one, since
/// [BookDraft.image] null means "no change" to app-api), and [onSubmit]
/// should call `updateBook` instead of `createBook` — see
/// `BookListPage._editBook`.
///
/// This is a `Column`, like [LoginForm] — it is taller than a phone screen, so
/// the caller is expected to put it inside a scroll view.
class AddBookForm extends StatefulWidget {
  const AddBookForm({
    super.key,
    this.source,
    this.initial,
    this.categories = const [],
    this.onSubmit,
    this.lookupIsbn,
    this.scanIsbn,
    this.isSubmitting = false,
  });

  /// Which shelf the book is being added to. Titles the form; the caller
  /// already knows which list it is inserting into, so it is not part of
  /// [BookDraft]. Ignored once [initial] is set — an edit is titled "Edit
  /// book" regardless of shelf.
  final BookSource? source;

  /// The book being edited, or null to add a new one.
  final BookDetail? initial;

  /// What the Category dropdown offers — `GET /v1/categories`. If an edited
  /// book's own category isn't in it (thinkerslane retired it), it is added
  /// so the book still shows what it is filed under.
  final List<BookCategory> categories;

  /// Awaited once the form validates. Throwing (e.g. an `ApiFailure`) keeps
  /// the sheet open with every field intact — see `BookListPage._addBook` for
  /// where the toast on failure actually lives.
  final Future<void> Function(BookDraft draft)? onSubmit;

  /// Looks an ISBN up (public book data, plus whether the store already has
  /// it) to prefill the form. Without it the form has no ISBN look-up, only
  /// the field. Throws `ApiFailure` when the request itself fails.
  final Future<IsbnLookup> Function(String isbn)? lookupIsbn;

  /// Reads an ISBN from the camera. Defaults to [IsbnScannerPage]; a test seam,
  /// since a camera cannot run in a widget test.
  final Future<String?> Function(BuildContext context)? scanIsbn;

  /// While true the button shows a spinner and stops accepting taps — set
  /// from outside for a caller that wants to gate submission on something
  /// beyond the request [onSubmit] itself makes.
  final bool isSubmitting;

  /// Opens the form in a modal sheet over the current page, to add a new
  /// book.
  ///
  /// Resolves to the finished [BookDraft] once [onSubmit] succeeds, or null
  /// if the sheet was dismissed without submitting — so the caller can
  /// `await` it and act only on a real result:
  ///
  /// ```dart
  /// final draft = await AddBookForm.show(
  ///   context,
  ///   source: widget.source,
  ///   categories: await provider.formCategories(),
  ///   onSubmit: (draft) => booksRepository.createBook(draft),
  /// );
  /// if (draft == null) return;
  /// ```
  static Future<BookDraft?> show(
    BuildContext context, {
    required BookSource source,
    required List<BookCategory> categories,
    required Future<void> Function(BookDraft draft) onSubmit,
    Future<IsbnLookup> Function(String isbn)? lookupIsbn,
  }) {
    return _showSheet(
      context,
      AddBookForm(
        source: source,
        categories: categories,
        onSubmit: onSubmit,
        lookupIsbn: lookupIsbn,
      ),
    );
  }

  /// Opens the form in a modal sheet, prefilled to edit an existing book —
  /// see [initial]. Same resolution rules as [show].
  ///
  /// ```dart
  /// final draft = await AddBookForm.showEdit(
  ///   context,
  ///   initial: detail,
  ///   categories: await provider.formCategories(),
  ///   onSubmit: (draft) => booksRepository.updateBook(detail.id, draft),
  /// );
  /// ```
  static Future<BookDraft?> showEdit(
    BuildContext context, {
    required BookDetail initial,
    required List<BookCategory> categories,
    required Future<void> Function(BookDraft draft) onSubmit,
    Future<IsbnLookup> Function(String isbn)? lookupIsbn,
  }) {
    return _showSheet(
      context,
      AddBookForm(
        initial: initial,
        categories: categories,
        onSubmit: onSubmit,
        lookupIsbn: lookupIsbn,
      ),
    );
  }

  static Future<BookDraft?> _showSheet(BuildContext context, AddBookForm form) {
    return showModalBottomSheet<BookDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The form is fourteen fields tall, so it needs most of the screen. The
      // sliver of list left behind it is what keeps it reading as a sheet over
      // this page rather than as a new screen — which matters here, because
      // the tab's bottom bar is deliberately never covered by a route.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      builder: (sheetContext) => Padding(
        // Lifts the sheet above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: form,
        ),
      ),
    );
  }

  @override
  State<AddBookForm> createState() => _AddBookFormState();
}

class _AddBookFormState extends State<AddBookForm> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();
  final _publisherController = TextEditingController();
  final _skuController = TextEditingController();
  final _isbnController = TextEditingController();
  final _authorController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountController = TextEditingController();
  final _quantityController = TextEditingController();

  BookLanguage? _language;
  BookCategory? _category;
  BookBinding? _binding;
  DiscountType _discountType = DiscountType.flat;
  BookStatus _status = BookStatus.active;
  XFile? _image;

  /// True while an ISBN look-up is in flight.
  bool _lookingUp = false;

  /// What the last look-up put in each field it filled, by field. A later
  /// look-up may replace a value that is still exactly this, never one the user
  /// has typed or changed since.
  final Map<String, String> _autoValues = {};

  /// True while [widget.onSubmit] is in flight — separate from
  /// [AddBookForm.isSubmitting], which the caller controls.
  bool _isSubmitting = false;

  bool get _isEditing => widget.initial != null;

  /// The dropdown's options: the fetched list, plus the edited book's own
  /// category when that list no longer has it.
  List<BookCategory> get _categoryOptions {
    final own = widget.initial?.category;
    return own == null || widget.categories.contains(own)
        ? widget.categories
        : [own, ...widget.categories];
  }

  @override
  void initState() {
    super.initState();

    final initial = widget.initial;
    if (initial == null) return;

    _titleController.text = initial.title;
    _subtitleController.text = initial.subtitle;
    _publisherController.text = initial.publisher;
    _skuController.text = initial.sku;
    _isbnController.text = initial.isbn;
    _authorController.text = initial.author;
    _descriptionController.text = initial.description;
    _priceController.text = initial.price.toStringAsFixed(2);
    // 0 reads as "no discount set" rather than a literal "0.00".
    _discountController.text = initial.discount == 0
        ? ''
        : initial.discount.toStringAsFixed(2);
    _quantityController.text = initial.quantity.toString();
    _language = initial.language;
    _category = initial.category;
    _binding = initial.binding;
    _discountType = initial.discountType;
    _status = initial.status;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _publisherController.dispose();
    _skuController.dispose();
    _isbnController.dispose();
    _authorController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _discountController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Validation
  // ---------------------------------------------------------------------------

  String? _required(String? value, String field) {
    if ((value ?? '').trim().isEmpty) return 'Please enter $field';
    return null;
  }

  String? _validatePrice(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return 'Please enter a price';

    final price = double.tryParse(raw);
    if (price == null) return 'Enter a price like 249.00';
    if (price <= 0) return 'Price must be greater than zero';
    return null;
  }

  String? _validateQuantity(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return 'Please enter a quantity';

    final quantity = int.tryParse(raw);
    if (quantity == null) return 'Enter a whole number';
    if (quantity < 0) return 'Quantity cannot be negative';
    return null;
  }

  /// Discount is optional, but a discount that is present has to make sense
  /// against the price — a flat ₹500 off a ₹200 book would sell at a loss, and
  /// 120% off would sell below free.
  String? _validateDiscount(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return null;

    final discount = double.tryParse(raw);
    if (discount == null) return 'Enter an amount like 50';
    if (discount < 0) return 'Discount cannot be negative';

    if (_discountType == DiscountType.percentage && discount > 90) {
      return 'A percentage discount cannot exceed 90';
    }

    if (_discountType == DiscountType.flat) {
      final price = double.tryParse(_priceController.text.trim());
      if (price != null && discount > price) {
        return 'Discount cannot be more than the price';
      }
    }

    return null;
  }

  /// Optional, but one that is entered has to be a real ISBN. Whether the store
  /// already has it is the API's call, made when the form is submitted.
  String? _validateIsbn(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return null;
    return toIsbn13(raw) == null ? 'Enter a valid 10 or 13 digit ISBN' : null;
  }

  // ---------------------------------------------------------------------------
  // ISBN: scan and look up
  // ---------------------------------------------------------------------------

  Future<void> _scan() async {
    FocusScope.of(context).unfocus();
    final isbn = await (widget.scanIsbn ?? IsbnScannerPage.open)(context);
    if (isbn == null || !mounted) return;
    _isbnController.text = isbn;
    await _lookUp(isbn);
  }

  Future<void> _lookUpTyped() async {
    FocusScope.of(context).unfocus();
    final isbn = toIsbn13(_isbnController.text);
    if (isbn == null) {
      AppToast.error(context, 'Enter a valid 10 or 13 digit ISBN first.');
      return;
    }
    await _lookUp(isbn);
  }

  Future<void> _lookUp(String isbn) async {
    final lookup = widget.lookupIsbn;
    if (lookup == null) return;

    setState(() => _lookingUp = true);
    try {
      final result = await lookup(isbn);
      if (!mounted) return;

      if (result.alreadyInStore) {
        AppToast.error(
          context,
          'A book with this ISBN is already in your store.',
        );
        return;
      }
      if (!result.found) {
        AppToast.error(
          context,
          'No details found for this ISBN. Please fill in the form by hand.',
        );
        return;
      }

      _fillFrom(result);
      AppToast.success(
        context,
        'Filled in from the ISBN. Please check the details.',
      );
    } on ApiFailure catch (failure) {
      if (mounted) AppToast.error(context, failure.message);
    } finally {
      if (mounted) setState(() => _lookingUp = false);
    }
  }

  /// Puts what the look-up found into the form. A field is filled when it is
  /// empty, or still holds exactly what an earlier look-up put there (a second
  /// scan on the same form); anything the user typed or changed is left alone.
  void _fillFrom(IsbnLookup found) {
    bool writable(String key, String current) =>
        current.trim().isEmpty || _autoValues[key] == current;

    void text(String key, TextEditingController controller, String value) {
      if (value.isEmpty || !writable(key, controller.text)) return;
      controller.text = value;
      _autoValues[key] = value;
    }

    setState(() {
      text('title', _titleController, found.title);
      text('subtitle', _subtitleController, found.subtitle);
      text('author', _authorController, found.author);
      text('publisher', _publisherController, found.publisher);
      text('description', _descriptionController, found.description);

      final language = BookLanguage.fromCode(found.language);
      if (language != null && writable('language', _language?.code ?? '')) {
        _language = language;
        _autoValues['language'] = language.code;
      }

      final category = matchCategory(_categoryOptions, found.categories);
      if (category != null && writable('category', '${_category?.id ?? ''}')) {
        _category = category;
        _autoValues['category'] = '${category.id}';
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Submit
  // ---------------------------------------------------------------------------

  Future<void> _submit() async {
    // Dismiss the keyboard first so validation errors aren't hidden behind it.
    FocusScope.of(context).unfocus();

    if (widget.isSubmitting || _isSubmitting) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      AppToast.error(context, 'Please fix the highlighted fields.');
      return;
    }

    final draft = BookDraft(
      title: _titleController.text.trim(),
      subtitle: _subtitleController.text.trim(),
      publisher: _publisherController.text.trim(),
      sku: _skuController.text.trim(),
      isbn: toIsbn13(_isbnController.text) ?? '',
      author: _authorController.text.trim(),
      // Safe to force: validation above rejects an empty dropdown.
      language: _language!,
      category: _category!,
      description: _descriptionController.text.trim(),
      binding: _binding!,
      price: double.parse(_priceController.text.trim()),
      discount: double.tryParse(_discountController.text.trim()) ?? 0,
      discountType: _discountType,
      quantity: int.parse(_quantityController.text.trim()),
      status: _status,
      image: _image,
    );

    setState(() => _isSubmitting = true);
    try {
      await widget.onSubmit?.call(draft);
      if (!mounted) return;
      Navigator.of(context).pop(draft);
    } catch (_) {
      // Swallowed on purpose: the caller reports the failure (see
      // BookListPage._addBook), and the sheet stays open with every field
      // intact so the submission can be retried without retyping anything.
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isEditing
                ? 'Edit book'
                : widget.source == null
                ? 'Add a book'
                : 'Add to ${widget.source!.label}',
            style: AppTypography.displayMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Fields marked * are required.',
            style: AppTypography.bodyMedium,
          ),

          const SizedBox(height: AppSpacing.xl),

          // ---- ISBN -----------------------------------------------------
          // First, because a scan fills in most of what follows.
          const FieldLabel('ISBN'),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _isbnController,
            hintText: 'Optional, 10 or 13 digits',
            prefixIcon: Icons.numbers_rounded,
            textInputAction: TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9Xx\- ]')),
              LengthLimitingTextInputFormatter(17),
            ],
            validator: _validateIsbn,
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.lookupIsbn != null)
                  IconButton(
                    key: const Key('isbn-lookup'),
                    tooltip: 'Fill in from the ISBN',
                    icon: _lookingUp
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search_rounded),
                    onPressed: _lookingUp ? null : _lookUpTyped,
                  ),
                IconButton(
                  key: const Key('isbn-scan'),
                  tooltip: 'Scan the barcode',
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  onPressed: _lookingUp ? null : _scan,
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Title ----------------------------------------------------
          const FieldLabel('Title', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _titleController,
            hintText: 'The Guide',
            prefixIcon: Icons.menu_book_outlined,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (value) => _required(value, 'a title'),
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Subtitle -------------------------------------------------
          const FieldLabel('Subtitle'),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _subtitleController,
            hintText: 'Optional',
            prefixIcon: Icons.short_text_rounded,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Author ---------------------------------------------------
          const FieldLabel('Author', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _authorController,
            hintText: 'R. K. Narayan',
            prefixIcon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: (value) => _required(value, 'an author'),
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Publisher ------------------------------------------------
          const FieldLabel('Publisher'),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            key: const Key('book-publisher'),
            controller: _publisherController,
            hintText: 'Optional, e.g. Ananda Publishers',
            prefixIcon: Icons.business_rounded,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            inputFormatters: [LengthLimitingTextInputFormatter(255)],
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- SKU ------------------------------------------------------
          const FieldLabel('SKU'),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _skuController,
            hintText: 'Optional, e.g. BL-0001',
            prefixIcon: Icons.qr_code_2_rounded,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            // Optional. When given, the API refuses one already in use.
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Language (dropdown) ---------------------------------------
          const FieldLabel('Language', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppDropdownField<BookLanguage>(
            value: _language,
            items: BookLanguage.values,
            labelBuilder: (language) => language.label,
            hintText: 'Select a language',
            prefixIcon: Icons.translate_rounded,
            onChanged: (language) => setState(() => _language = language),
            validator: (language) =>
                language == null ? 'Please select a language' : null,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Category (dropdown) ---------------------------------------
          const FieldLabel('Category', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppDropdownField<BookCategory>(
            value: _category,
            items: _categoryOptions,
            labelBuilder: (category) => category.label,
            hintText: 'Select a category',
            prefixIcon: Icons.category_outlined,
            onChanged: (category) => setState(() => _category = category),
            validator: (category) =>
                category == null ? 'Please select a category' : null,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Binding (dropdown) ----------------------------------------
          const FieldLabel('Binding', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppDropdownField<BookBinding>(
            value: _binding,
            items: BookBinding.values,
            labelBuilder: (binding) => binding.label,
            hintText: 'Select a binding',
            prefixIcon: Icons.auto_stories_outlined,
            onChanged: (binding) => setState(() => _binding = binding),
            validator: (binding) =>
                binding == null ? 'Please select a binding' : null,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Description ------------------------------------------------
          const FieldLabel('Description'),
          const SizedBox(height: AppSpacing.labelGap),
          AppTextField(
            controller: _descriptionController,
            hintText: 'What is this book about?',
            prefixIcon: Icons.notes_rounded,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.newline,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Price + quantity -------------------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Price', isRequired: true),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _priceController,
                      hintText: '249.00',
                      prefixIcon: Icons.currency_rupee_rounded,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      validator: _validatePrice,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Quantity', isRequired: true),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _quantityController,
                      hintText: '10',
                      prefixIcon: Icons.inventory_2_outlined,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: _validateQuantity,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Discount + discount type -----------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Discount'),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _discountController,
                      hintText: '0',
                      prefixIcon: Icons.local_offer_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      validator: _validateDiscount,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Discount type'),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppDropdownField<DiscountType>(
                      value: _discountType,
                      items: DiscountType.values,
                      labelBuilder: (type) => type.label,
                      hintText: 'Flat',
                      prefixIcon: Icons.percent_rounded,
                      onChanged: (type) {
                        if (type == null) return;
                        setState(() => _discountType = type);
                        // Switching flat ↔ percentage changes what counts as a
                        // valid discount, so re-check the amount beside it.
                        _formKey.currentState?.validate();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Cover image ----------------------------------------------
          const FieldLabel('Cover image', isRequired: false),
          const SizedBox(height: AppSpacing.labelGap),
          if (_isEditing &&
              _image == null &&
              widget.initial!.imageUrl != null) ...[
            _CurrentCover(imageUrl: widget.initial!.imageUrl!),
            const SizedBox(height: AppSpacing.sm),
          ],
          ImagePickerField(
            value: _image,
            hintText: _isEditing
                ? 'Choose a new cover image'
                : 'Choose a cover image',
            helperText: 'JPG or PNG. Downscaled to 1600px on upload.',
            onChanged: (file) => setState(() => _image = file),
            // A new cover is required to create a book, but optional on an
            // edit — leaving it untouched keeps the current one (see
            // BookDraft.image), so there's nothing to validate.
            validator: (file) =>
                !_isEditing && file == null ? 'Please add a cover image' : null,
          ),

          const SizedBox(height: AppSpacing.fieldGap),

          // ---- Status ------------------------------------------------------
          const FieldLabel('Status', isRequired: true),
          const SizedBox(height: AppSpacing.labelGap),
          AppDropdownField<BookStatus>(
            value: _status,
            items: BookStatus.values,
            labelBuilder: (status) => status.label,
            hintText: 'Active',
            prefixIcon: Icons.toggle_on_outlined,
            onChanged: (status) {
              if (status == null) return;
              setState(() => _status = status);
            },
          ),

          const SizedBox(height: AppSpacing.xl),

          CtaButton(
            label: _isEditing ? 'SAVE CHANGES' : 'ADD BOOK',
            icon: _isEditing
                ? Icons.check_rounded
                : Icons.arrow_forward_rounded,
            isLoading: widget.isSubmitting || _isSubmitting,
            onPressed: _submit,
          ),

          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}

/// The book's current cover, shown above the picker while editing so
/// leaving the field alone reads as "keep this" rather than "there's
/// nothing here" — the picker itself never learns about a remote URL, it
/// only ever holds a freshly-picked [XFile].
class _CurrentCover extends StatelessWidget {
  const _CurrentCover({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: AppRadius.xsAll,
          child: Image.network(
            imageUrl,
            width: AppSizes.tileLg,
            height: AppSizes.tileLg,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: AppSizes.tileLg,
              height: AppSizes.tileLg,
              color: AppColors.dividerColor,
              child: Icon(
                Icons.broken_image_outlined,
                color: AppColors.iconMuted,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Current cover — pick a new photo below to replace it.',
            style: AppTypography.caption,
          ),
        ),
      ],
    );
  }
}
