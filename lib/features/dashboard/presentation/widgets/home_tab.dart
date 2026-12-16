import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';
import 'package:bookslane_app/features/dashboard/presentation/widgets/greeting_banner.dart';
import 'package:bookslane_app/features/dashboard/presentation/widgets/stat_card.dart';
import 'package:bookslane_app/features/team/presentation/providers/seller_filter_controller.dart';
import 'package:bookslane_app/features/team/presentation/widgets/sales_by_seller_card.dart';
import 'package:bookslane_app/features/team/presentation/widgets/seller_filter_bar.dart';

// "Today's visits" is switched off for now: it showed placeholder data and
// there is no visits API yet. visit_card.dart and section_header.dart are kept
// for when it comes back.

/// The Home tab: a greeting and today's headline figures, all from
/// `GET /v1/dashboard/summary`. Just the body — the app bar and bottom bar
/// belong to the shell.
///
/// The publisher can narrow every figure to one seller (the bar shared with
/// the Orders tab) and sees the day split by seller; a team member sees only
/// their own sales, whatever is asked.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  late final _HomeController _home;
  late final SellerFilterController _filter;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    _filter = context.read<SellerFilterController>();
    _home = _HomeController(
      context.read<DashboardRepository>(),
      onSummary: (s) => _filter.updateFrom(s.bySeller),
    );
    _filter.addListener(_onFilterChanged);
    _loadedFor = _filter.selected;
    _home.load(sellerId: _loadedFor);
  }

  void _onFilterChanged() {
    if (_filter.selected == _loadedFor) return;
    _loadedFor = _filter.selected;
    _home.load(sellerId: _loadedFor);
  }

  @override
  void dispose() {
    _filter.removeListener(_onFilterChanged);
    _home.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<_HomeController>.value(
      value: _home,
      child: const _HomeView(),
    );
  }
}

class _HomeController extends ChangeNotifier {
  _HomeController(this._repository, {this.onSummary});

  final DashboardRepository _repository;
  final void Function(DashboardSummary summary)? onSummary;

  DashboardSummary? summary;
  String? error;
  bool isLoading = false;
  String? _sellerId;
  int _request = 0;
  bool _disposed = false;

  /// [sellerId] narrows the figures (publisher only); [keep] re-reads with the
  /// current narrowing, which is what pull-to-refresh wants.
  Future<void> load({String? sellerId, bool keep = false}) async {
    if (!keep) _sellerId = sellerId;
    final request = ++_request;
    isLoading = true;
    error = null;
    _notify();

    try {
      final fetched = await _repository.fetchSummary(sellerId: _sellerId);
      if (request != _request) return; // a newer choice won
      summary = fetched;
      onSummary?.call(fetched);
    } on ApiFailure catch (failure) {
      if (request != _request) return;
      error = failure.message;
    } finally {
      if (request == _request) {
        isLoading = false;
        _notify();
      }
    }
  }

  Future<void> refresh() => load(keep: true);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  @override
  Widget build(BuildContext context) {
    final home = context.watch<_HomeController>();
    final summary = home.summary;

    // Until the summary arrives (or if it can't), fall back to the signed-in
    // user's name and a neutral hello — never a wrong "Good morning".
    final fallbackName = context.select<AuthProvider, String>(
      (auth) => auth.user?.displayName ?? 'there',
    );
    final name = (summary?.name.isNotEmpty ?? false)
        ? summary!.name
        : fallbackName;

    return RefreshIndicator(
      onRefresh: home.refresh,
      // A scroll view whose single child fills the screen and centres its
      // content: vertically in the middle when it fits, scrolling (and
      // pull-to-refresh) when it doesn't.
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GreetingBanner(
                    greeting: '${summary?.greeting ?? 'Welcome'}, $name',
                    headline: summary == null
                        ? (home.isLoading
                              ? 'Loading your day…'
                              : 'Welcome back')
                        : _ordersHeadline(summary.ordersToday),
                    note: summary == null
                        ? ''
                        : '${_money(summary.revenueToday)} revenue today',
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // Publisher only (draws nothing for a team member).
                  const SellerFilterBar(),
                  const SizedBox(height: AppSpacing.sm),

                  if (summary == null && home.error != null)
                    _ErrorCard(message: home.error!, onRetry: home.refresh)
                  else ...[
                    _StatsRow(summary: summary),
                    if ((summary?.bySeller?.length ?? 0) > 1) ...[
                      const SizedBox(height: AppSpacing.md),
                      SalesBySellerCard(rows: summary!.bySeller!),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _ordersHeadline(int orders) => switch (orders) {
    0 => 'No orders yet today',
    1 => '1 order today',
    _ => '$orders orders today',
  };
}

/// The three headline figures. Equal widths, so they stay aligned whatever the
/// numbers are. `null` summary (still loading) shows dashes.
class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.summary});

  final DashboardSummary? summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;

    // One horizontal card per figure, stacked.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatCard(
          icon: Icons.shopping_bag_outlined,
          iconColor: AppColors.brandPrimary,
          value: s == null ? '—' : _count(s.ordersToday),
          label: 'Orders today',
        ),
        const SizedBox(height: AppSpacing.sm),
        StatCard(
          icon: Icons.auto_stories_outlined,
          iconColor: AppColors.successText,
          value: s == null ? '—' : _count(s.copiesToday),
          label: 'Books sold today',
        ),
        const SizedBox(height: AppSpacing.sm),
        StatCard(
          icon: Icons.inventory_2_outlined,
          iconColor: AppColors.ctaBackground,
          value: s == null ? '—' : _count(s.totalProducts),
          label: 'Products',
        ),
        const SizedBox(height: AppSpacing.sm),
        StatCard(
          icon: Icons.account_balance_wallet_outlined,
          iconColor: AppColors.warningText,
          value: s == null ? '—' : _compactMoney(s.revenueToday),
          label: 'Revenue today',
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(onPressed: onRetry, child: const Text('TRY AGAIN')),
        ],
      ),
    );
  }
}

/// 1248 → "1,248".
String _count(int value) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}

/// "₹530.70" for the banner line.
String _money(double value) => '₹${value.toStringAsFixed(2)}';

/// Fits a stat card: ₹530.7 · ₹12,450 · ₹1.2L · ₹3.4Cr.
String _compactMoney(double value) {
  String trim(double v) =>
      v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  if (value >= 10000000) return '₹${trim(value / 10000000)}Cr';
  if (value >= 100000) return '₹${trim(value / 100000)}L';
  if (value >= 1000) return '₹${_count(value.round())}';
  return '₹${trim(value)}';
}
