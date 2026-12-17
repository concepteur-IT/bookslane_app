import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/auth/domain/entities/user.dart';
import 'package:bookslane_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:bookslane_app/features/books/domain/entities/delete_request.dart';

DeleteRequest request(
  String id, {
  String title = 'Dune',
  DeleteRequestStatus status = DeleteRequestStatus.pending,
  String by = 'Asha',
  String? device = 'Pixel 7',
  int quantity = 14,
  String? decidedBy,
  DateTime? decidedAt,
}) => DeleteRequest(
  id: id,
  bookId: '9$id',
  title: title,
  author: 'F. Herbert',
  isbn: '9780306406157',
  quantity: quantity,
  status: status,
  requestedByName: by,
  requestedDeviceName: device,
  requestedAt: DateTime.utc(2027, 1, 2, 3, 30, 45),
  decidedByName: decidedBy,
  decidedAt: decidedAt,
);

/// An in-memory [DeleteRequestsRepository] the tests drive.
class FakeDeleteRequests implements DeleteRequestsRepository {
  FakeDeleteRequests([List<DeleteRequest> initial = const []])
    : requests = [...initial];

  final List<DeleteRequest> requests;
  final asked = <String>[];
  final calls = <String>[];

  /// Thrown by the next call of any kind, then cleared.
  ApiFailure? failNext;

  /// Runs when a member asks, e.g. to take the book off the fake shelf.
  void Function(String bookId)? onAsk;

  void _maybeFail() {
    final f = failNext;
    failNext = null;
    if (f != null) throw f;
  }

  @override
  Future<void> ask(String bookId) async {
    calls.add('ask:$bookId');
    _maybeFail();
    asked.add(bookId);
    onAsk?.call(bookId);
  }

  @override
  Future<DeleteRequestList> list() async {
    calls.add('list');
    _maybeFail();
    return DeleteRequestList(
      requests: [...requests],
      pendingCount: requests.where((r) => r.isPending).length,
    );
  }

  void _decide(String id, DeleteRequestStatus to) {
    final i = requests.indexWhere((r) => r.id == id);
    final r = requests[i];
    requests[i] = request(
      r.id,
      title: r.title,
      status: to,
      by: r.requestedByName,
      device: r.requestedDeviceName,
      quantity: r.quantity,
      decidedBy: 'Ashim',
      decidedAt: DateTime.utc(2027, 1, 3),
    );
  }

  @override
  Future<void> approve(String requestId) async {
    calls.add('approve:$requestId');
    _maybeFail();
    _decide(requestId, DeleteRequestStatus.approved);
  }

  @override
  Future<void> cancel(String requestId) async {
    calls.add('cancel:$requestId');
    _maybeFail();
    _decide(requestId, DeleteRequestStatus.cancelled);
  }
}

/// Signs in as a team member (or the owner) with no network.
class AuthAs implements AuthRepository {
  AuthAs({this.member = false});

  final bool member;

  User get _user => User(
    id: '7',
    email: 'a@b.c',
    name: member ? 'Asha' : 'Ashim',
    role: member ? 'worker' : 'publisher',
    ownerId: '5',
  );

  @override
  Future<User> login({required String email, required String password}) async =>
      _user;

  @override
  Future<User?> restoreSession() async => _user;

  @override
  Future<void> logout() async {}

  @override
  Future<void> requestPasswordReset(String email) async {}

  @override
  Future<String> verifyResetOtp({
    required String email,
    required String otp,
  }) async => 'token';

  @override
  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}
}
