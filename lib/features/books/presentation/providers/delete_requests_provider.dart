import 'package:flutter/foundation.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';

/// How many delete requests wait for the shop owner. Shared by the Books hub
/// button, the home-screen notice and the requests screen, so a decision made
/// on one updates the others.
///
/// Quiet by design: when the count cannot be read there is simply no notice.
class DeleteRequestsBadge extends ChangeNotifier {
  DeleteRequestsBadge(this._repository);

  final DeleteRequestsRepository _repository;
  int _count = 0;
  bool _disposed = false;

  int get count => _count;

  Future<void> load() async {
    try {
      final list = await _repository.list();
      _set(list.pendingCount);
    } on ApiFailure {
      // No notice is better than an error on the home screen.
    }
  }

  void _set(int value) {
    if (_disposed || value == _count) return;
    _count = value;
    notifyListeners();
  }

  /// A decision was made on the requests screen.
  void update(int pending) => _set(pending);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The owner's requests screen: those waiting, then those already decided.
class DeleteRequestsProvider extends ChangeNotifier {
  DeleteRequestsProvider(this._repository, {this.badge});

  final DeleteRequestsRepository _repository;

  /// Told how many still wait, after every load.
  final DeleteRequestsBadge? badge;

  List<DeleteRequest> _requests = const [];
  bool _isLoading = false;
  bool _loaded = false;
  String? _error;
  String? _busyId;
  bool _disposed = false;

  List<DeleteRequest> get waiting =>
      _requests.where((r) => r.isPending).toList(growable: false);
  List<DeleteRequest> get decided =>
      _requests.where((r) => !r.isPending).toList(growable: false);
  bool get isLoading => _isLoading;
  bool get hasLoaded => _loaded;
  String? get error => _error;

  /// The request being decided right now, whose buttons are off.
  String? get busyId => _busyId;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    _notify();
    try {
      final list = await _repository.list();
      _requests = list.requests;
      _loaded = true;
      badge?.update(list.pendingCount);
    } on ApiFailure catch (failure) {
      _error = failure.message;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Confirms the deletion. Returns null on success, else the reason.
  Future<String?> approve(DeleteRequest request) =>
      _decide(request, _repository.approve);

  /// Cancels it, so the book comes back. Returns null on success, else the reason.
  Future<String?> cancel(DeleteRequest request) =>
      _decide(request, _repository.cancel);

  Future<String?> _decide(
    DeleteRequest request,
    Future<void> Function(String id) act,
  ) async {
    if (_busyId != null) return 'Please wait a moment.';
    _busyId = request.id;
    _notify();
    String? failure;
    try {
      await act(request.id);
    } on ApiFailure catch (e) {
      failure = e.message;
    }
    _busyId = null;
    // Reload either way: after a refusal ("already decided") the list should
    // show how things really stand.
    await load();
    return failure;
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
