/// Where a member's request to delete a My Store book stands.
enum DeleteRequestStatus {
  /// Waiting for the shop owner. The book is hidden meanwhile.
  pending,

  /// The owner confirmed: the book is deleted for good.
  approved,

  /// The owner cancelled: the book is back on the shelf.
  cancelled,
}

/// One member's request to delete a book. The book's own fields are a
/// snapshot, so the request still reads after the book is gone.
class DeleteRequest {
  const DeleteRequest({
    required this.id,
    required this.bookId,
    required this.title,
    required this.status,
    required this.requestedByName,
    required this.requestedAt,
    this.author,
    this.isbn,
    this.quantity = 0,
    this.requestedDeviceName,
    this.decidedByName,
    this.decidedAt,
  });

  final String id;
  final String bookId;
  final String title;
  final String? author;
  final String? isbn;

  /// Copies on the shelf when it was asked.
  final int quantity;
  final DeleteRequestStatus status;
  final String requestedByName;
  final String? requestedDeviceName;
  final DateTime requestedAt;
  final String? decidedByName;
  final DateTime? decidedAt;

  bool get isPending => status == DeleteRequestStatus.pending;
}

/// The inbox: newest first, and how many still wait for the owner.
class DeleteRequestList {
  const DeleteRequestList({required this.requests, required this.pendingCount});

  final List<DeleteRequest> requests;
  final int pendingCount;
}

abstract interface class DeleteRequestsRepository {
  /// A team member's Delete on a My Store book: hides it and asks the owner.
  /// Throws `ApiFailure` when the server refused (`BOOK_NOT_FOUND` if it was
  /// already asked for).
  Future<void> ask(String bookId);

  /// The owner's inbox, pending and decided (the last 100).
  Future<DeleteRequestList> list();

  /// The owner confirms: the book is deleted for good.
  Future<void> approve(String requestId);

  /// The owner cancels: the book comes back.
  Future<void> cancel(String requestId);
}
