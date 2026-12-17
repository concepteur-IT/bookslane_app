/// One entry of the shop's book history: who did what, to which book, from
/// which phone. Read by the publisher only (`GET /v1/catalogue/changes`).
class CatalogueChange {
  const CatalogueChange({
    required this.id,
    required this.source,
    required this.title,
    required this.action,
    this.author,
    required this.fields,
    required this.actorName,
    required this.actorRole,
    required this.deviceName,
    required this.outcome,
    required this.at,
  });

  final String id;

  /// `store` (My Store) or `publishing` (My Publishings).
  final String source;
  final String title;

  /// The book's author when it was changed; null for older rows.
  final String? author;

  /// `created`, `updated`, `quantity` or `deleted`.
  final String action;

  /// What changed, field by field, already in words ("Price: 250 → 299").
  final List<String> fields;
  final String actorName;

  /// `publisher` or `worker`.
  final String actorRole;
  final String? deviceName;

  /// `pending`, `applied` or `failed`. A failed attempt stays visible.
  final String outcome;
  final DateTime at;

  bool get isFailed => outcome == 'failed';
  bool get isPending => outcome == 'pending';
  bool get isStore => source == 'store';
}

/// A page of the history, newest first.
class CatalogueChangePage {
  const CatalogueChangePage({
    required this.changes,
    required this.page,
    required this.pageCount,
  });

  final List<CatalogueChange> changes;
  final int page;
  final int pageCount;

  bool get hasMore => page < pageCount;
}

/// Throws `ApiFailure` and nothing else.
abstract interface class CatalogueActivityRepository {
  /// [actorId] narrows to one person; [source] to one shelf.
  Future<CatalogueChangePage> fetch({
    int page = 1,
    String? actorId,
    String? source,
  });
}
