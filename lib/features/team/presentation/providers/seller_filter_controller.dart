import 'package:flutter/foundation.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/dashboard/domain/dashboard_summary.dart';

/// One choice in the "whose sales" bar.
class SellerOption {
  const SellerOption({required this.id, required this.label, this.note});

  /// What the API takes as `seller_id`: `me`, or a team member's id.
  final String id;
  final String label;

  /// "removed" / "suspended" — shown beside the name. Removed members stay
  /// choosable: their sales are history the publisher still needs to see.
  final String? note;
}

/// Whose sales the publisher is looking at. **One selection for the Home
/// figures and the Orders list**, so choosing "Asha" on Home shows Asha's
/// orders too.
///
/// For a team member [enabled] is false and nothing is ever selected: the
/// server shows them only their own sales whatever is asked.
class SellerFilterController extends ChangeNotifier {
  SellerFilterController(this._repository, {required this.enabled});

  final DashboardRepository _repository;
  final bool enabled;

  /// Null = everyone; `me` = the publisher's own; otherwise a member's id.
  String? _selected;
  List<SellerOption> _options = const [];
  bool _loading = false;

  String? get selected => _selected;

  /// "Me" first, then each member in the server's order. Empty until the
  /// breakdown has been seen.
  List<SellerOption> get options => _options;

  /// Worth showing: there is someone besides the publisher to filter by.
  bool get hasChoices => enabled && _options.length > 1;

  /// "Asha" / "Me" / "All" — for headings.
  String get selectedLabel {
    if (_selected == null) return 'All sellers';
    for (final o in _options) {
      if (o.id == _selected) return o.label;
    }
    return 'Seller';
  }

  void select(String? sellerId) {
    if (!enabled || _selected == sellerId) return;
    _selected = sellerId;
    notifyListeners();
  }

  /// Learns the choices from a summary's breakdown. Ignored when the summary
  /// has none (it was narrowed to one seller): the last full list is kept.
  void updateFrom(List<SellerSales>? rows) {
    if (!enabled || rows == null) return;
    final next = <SellerOption>[
      for (final r in rows)
        if (!r.isUnknown)
          SellerOption(
            id: r.isOwner ? 'me' : r.sellerId!,
            label: r.isOwner ? 'Me' : r.name,
            note: switch (r.status) {
              'removed' => 'removed',
              'suspended' => 'suspended',
              _ => null,
            },
          ),
    ];
    if (_sameAs(next)) return;
    _options = next;
    // The chosen member can't vanish from the list, but be safe.
    if (_selected != null && !next.any((o) => o.id == _selected)) {
      _selected = null;
    }
    notifyListeners();
  }

  /// For the Orders tab opened before Home has loaded: asks for the shop
  /// summary once, only to learn the choices.
  Future<void> ensureOptions() async {
    if (!enabled || _options.isNotEmpty || _loading) return;
    _loading = true;
    try {
      updateFrom((await _repository.fetchSummary()).bySeller);
    } on ApiFailure {
      // The bar just stays hidden; Home will try again.
    } finally {
      _loading = false;
    }
  }

  bool _sameAs(List<SellerOption> next) {
    if (next.length != _options.length) return false;
    for (var i = 0; i < next.length; i++) {
      if (next[i].id != _options[i].id ||
          next[i].label != _options[i].label ||
          next[i].note != _options[i].note) {
        return false;
      }
    }
    return true;
  }
}
