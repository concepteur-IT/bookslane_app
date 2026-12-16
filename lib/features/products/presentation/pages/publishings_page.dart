import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/filters/catalog_filters.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/auth/presentation/is_team_member.dart';
import 'package:bookslane_app/features/books/domain/repositories/books_repository.dart';
import 'package:bookslane_app/features/products/domain/entities/editable_product.dart';
import 'package:bookslane_app/features/products/domain/entities/product.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/presentation/pages/add_product_page.dart';
import 'package:bookslane_app/features/products/domain/repositories/products_repository.dart';
import 'package:bookslane_app/features/products/presentation/providers/products_provider.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_card.dart';
import 'package:bookslane_app/features/products/presentation/widgets/product_details_dialog.dart';
import 'package:bookslane_app/features/books/presentation/pages/isbn_scanner_page.dart';

/// My Publishings — the signed-in publisher's catalogue from `/v1/products`.
///
/// Creates its own [ProductsProvider] so the list state lives and dies with
/// the screen; the repository comes from the app-wide graph.
class PublishingsPage extends StatelessWidget {
  const PublishingsPage({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ProductsProvider>(
      create: (_) =>
          ProductsProvider(context.read<ProductsRepository>())..load(),
      child: _PublishingsView(onBack: onBack),
    );
  }
}

class _PublishingsView extends StatelessWidget {
  const _PublishingsView({this.onBack});

  final VoidCallback? onBack;

  /// The pencil: opens the full edit form, pre-filled from the server's
  /// current copy of the book (never from the trimmed list row).
  Future<void> _editProduct(BuildContext context, Product product) async {
    final provider = context.read<ProductsProvider>();
    final products = context.read<ProductsRepository>();
    final categories = context.read<BooksRepository>().fetchCategories;

    EditableProduct? book;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      ),
    );
    try {
      book = await products.fetchForEdit(product.id);
    } on ApiFailure catch (failure) {
      if (context.mounted) AppToast.error(context, failure.message);
    } finally {
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    }
    if (book == null || !context.mounted) return;

    final saved = await Navigator.of(context).push<ProductDraft>(
      MaterialPageRoute<ProductDraft>(
        builder: (pageContext) => AddProductPage(
          initial: book,
          loadCategories: categories,
          lookupIsbn: products.lookupIsbn,
          onSubmit: (draft) async {
            try {
              await products.updateProduct(product.id, draft);
            } on ApiFailure catch (failure) {
              if (pageContext.mounted) {
                AppToast.error(pageContext, failure.message);
              }
              rethrow; // keeps the form open with everything typed in
            }
          },
        ),
      ),
    );

    if (saved != null) {
      unawaited(provider.refresh());
      if (context.mounted) AppToast.success(context, '${saved.name} updated.');
    }
  }

  /// The bin: asks first, then files a delete request with thinkerslane. Its
  /// admin decides, so the book stays in the list for now.
  Future<void> _requestDelete(BuildContext context, Product product) async {
    final products = context.read<ProductsRepository>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ask thinkerslane to delete?'),
        content: Text(
          'A delete request for "${product.name}" will be sent to thinkerslane. '
          'The book stays listed until their admin approves it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-delete-product'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ctaBackground,
            ),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      ),
    );
    ApiFailure? failed;
    try {
      await products.requestDelete(product.id);
    } on ApiFailure catch (failure) {
      failed = failure;
    } finally {
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    }
    if (!context.mounted) return;

    if (failed != null) {
      AppToast.error(context, failed.message);
    } else {
      AppToast.success(
        context,
        'Delete request for "${product.name}" was sent to thinkerslane.',
      );
    }
  }

  Future<void> _addProduct(BuildContext context) async {
    final provider = context.read<ProductsProvider>();
    final products = context.read<ProductsRepository>();
    final categories = context.read<BooksRepository>().fetchCategories;

    final draft = await Navigator.of(context).push<ProductDraft>(
      MaterialPageRoute<ProductDraft>(
        builder: (pageContext) => AddProductPage(
          loadCategories: categories,
          lookupIsbn: products.lookupIsbn,
          onSubmit: (draft) async {
            try {
              await products.createProduct(draft);
            } on ApiFailure catch (failure) {
              if (pageContext.mounted) {
                AppToast.error(pageContext, failure.message);
              }
              rethrow; // keeps the form open with everything typed in
            }
          },
        ),
      ),
    );

    if (draft != null) {
      unawaited(provider.refresh());
      if (context.mounted) AppToast.success(context, '${draft.name} added.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductsProvider>();

    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      // The page owns its bar: on an inner screen the logo and app name earn
      // less than the space they cost.
      appBar: InnerPageAppBar(
        title: 'My Publishings',
        subtitle: provider.total > 0 ? '${provider.total} titles' : null,
        onBack: onBack,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: AddPillButton(onPressed: () => _addProduct(context)),
          ),
          IconButton(
            onPressed: provider.refresh,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.iconPrimary,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: _PublishingsToolbar(provider: provider),
          ),

          Expanded(
            child: _Body(
              provider: provider,
              onEdit: _editProduct,
              onDelete: _requestDelete,
            ),
          ),
        ],
      ),
    );
  }
}

/// Search, filter and sort on one line — the Shop's toolbar, over
/// [ProductsProvider]. Stateful only to own the key the overlays anchor to.
class _PublishingsToolbar extends StatefulWidget {
  const _PublishingsToolbar({required this.provider});

  final ProductsProvider provider;

  @override
  State<_PublishingsToolbar> createState() => _PublishingsToolbarState();
}

class _PublishingsToolbarState extends State<_PublishingsToolbar> {
  final GlobalKey _anchor = GlobalKey();

  Future<void> _openFilters() async {
    final provider = widget.provider;
    final filters = await showAnchoredPanel<CatalogFilters>(
      context: context,
      anchor: _anchor,
      builder: (_) => DynamicFilterPanel(
        spec: ProductsProvider.filterSpec,
        initial: provider.filters,
        loadFacets: provider.loadFacets,
      ),
    );
    if (filters != null) await provider.setFilters(filters);
  }

  Future<void> _openSort() async {
    final sort = await showAnchoredPanel<ProductSort>(
      context: context,
      anchor: _anchor,
      maxWidth: 280,
      builder: (_) => SortPanel<ProductSort>(
        options: ProductSort.values,
        selected: widget.provider.sort,
        initial: ProductSort.initial,
        labelOf: (sort) => sort.label,
      ),
    );
    if (sort != null) await widget.provider.setSort(sort);
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;

    return ListToolbar(
      key: _anchor,
      searchHint: 'Name, author, code or ISBN',
      scanner: IsbnScannerPage.open,
      filterCount: provider.filters.activeCount(
        ProductsProvider.filterSpec.initial,
      ),
      isSorted: provider.sort != ProductSort.initial,
      onSearchChanged: provider.setSearch,
      onFilterPressed: _openFilters,
      onSortPressed: _openSort,
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.provider,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductsProvider provider;
  final Future<void> Function(BuildContext, Product) onEdit;
  final Future<void> Function(BuildContext, Product) onDelete;

  @override
  Widget build(BuildContext context) {
    // First load only: later refetches keep the list on screen and dim it, so
    // paging doesn't flash an empty page.
    if (provider.status == ProductsStatus.loading &&
        provider.products.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.status == ProductsStatus.error) {
      return _ErrorState(
        message: provider.errorMessage ?? 'Something went wrong.',
        onRetry: provider.refresh,
      );
    }

    if (provider.products.isEmpty) {
      return const _EmptyState();
    }

    return Opacity(
      opacity: provider.isLoading ? 0.5 : 1,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: [
          for (final product in provider.products) ...[
            ProductCard(
              product: product,
              onViewDetails: () => ProductDetailsDialog.show(context, product),
              onEditQuantity: () => onEdit(context, product),
              // The owner only: a team member can't delete a publishing.
              onDelete: isTeamMember(context)
                  ? null
                  : () => onDelete(context, product),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],

          const SizedBox(height: AppSpacing.xs),

          PaginationBar(
            shown: provider.products.length,
            total: provider.total,
            page: provider.currentPage,
            pageCount: provider.totalPages,
            onPrevious: provider.hasPrevious ? provider.previousPage : null,
            onNext: provider.hasNext ? provider.nextPage : null,
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: AppSizes.logoTile,
              color: AppColors.disabledText,
            ),
            const SizedBox(height: AppSpacing.md),
            Text('No products here.', style: AppTypography.titleLarge),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Nothing matches this search or filter.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: AppSizes.logoTile,
              color: AppColors.disabledText,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(onPressed: onRetry, child: const Text('TRY AGAIN')),
          ],
        ),
      ),
    );
  }
}
