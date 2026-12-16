import 'package:flutter/foundation.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/team/domain/catalogue_activity.dart';

/// The publisher's Activity list: newest first, a page at a time.
class ActivityProvider extends ChangeNotifier {
  ActivityProvider(this._repository);

  final CatalogueActivityRepository _repository;

  final List<CatalogueChange> _changes = [];
  int _page = 0;
  bool _hasMore = true;
  bool _isLoading = false;
  String? _error;
  String? _actorId;
  int _request = 0;
  bool _disposed = false;

  List<CatalogueChange> get changes => List.unmodifiable(_changes);
  bool get isLoading => _isLoading;
  bool get hasMore => _hasMore;
  String? get error => _error;
  String? get actorId => _actorId;

  /// First page, replacing what is shown. [actorId] narrows to one person.
  Future<void> load({String? actorId, bool keep = false}) {
    if (!keep) _actorId = actorId;
    _changes.clear();
    _page = 0;
    _hasMore = true;
    return _fetchNext();
  }

  Future<void> loadMore() {
    if (_isLoading || !_hasMore) return Future.value();
    return _fetchNext();
  }

  Future<void> _fetchNext() async {
    final request = ++_request;
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final result = await _repository.fetch(
        page: _page + 1,
        actorId: _actorId,
      );
      if (request != _request) return;
      _page = result.page;
      _hasMore = result.hasMore;
      _changes.addAll(result.changes);
    } on ApiFailure catch (failure) {
      if (request != _request) return;
      _error = failure.message;
    } finally {
      if (request == _request) {
        _isLoading = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
