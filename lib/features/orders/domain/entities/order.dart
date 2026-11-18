/// One cart line as the API wants it: which book and how many. The price is
/// deliberately absent — the server reads it from the catalogue.
class OrderItemRequest {
  const OrderItemRequest({required this.bookId, required this.quantity});

  /// [ShopBook.id], e.g. `store-12`.
  final String bookId;
  final int quantity;

  Map<String, dynamic> toJson() => {'book_id': bookId, 'quantity': quantity};
}

/// Who the order is for, as the seller typed it at checkout.
/// How the customer paid. Chosen at checkout; both are settled outside the app.
enum PaymentMethod {
  cash('cash', 'Cash'),
  qr('qr', 'QR code');

  const PaymentMethod(this.value, this.label);

  /// What the API stores in `payment_method`.
  final String value;
  final String label;
}

/// A customer the seller has sold to before — a suggestion for the checkout form.
class CustomerSuggestion {
  const CustomerSuggestion({
    required this.id,
    required this.name,
    required this.mobile,
    this.email = '',
    this.address = '',
  });

  final String id;
  final String name;
  final String mobile;
  final String email;
  final String address;
}

class CustomerDetails {
  const CustomerDetails({
    required this.name,
    required this.mobile,
    this.email = '',
    this.address = '',
  });

  /// Full name; the server splits it into first and last name.
  final String name;
  final String mobile;
  final String email;
  final String address;

  Map<String, dynamic> toJson() => {
    'name': name,
    'mobile': mobile,
    // Blank optional fields are left out — the API treats them as absent.
    if (email.isNotEmpty) 'email': email,
    if (address.isNotEmpty) 'address': address,
  };

  @override
  bool operator ==(Object other) =>
      other is CustomerDetails &&
      other.name == name &&
      other.mobile == mobile &&
      other.email == email &&
      other.address == address;

  @override
  int get hashCode => Object.hash(name, mobile, email, address);
}

/// An order the server has accepted.
class PlacedOrder {
  const PlacedOrder({
    required this.id,
    required this.orderNumber,
    required this.subtotal,
    required this.discountAmount,
    required this.total,
    this.placedAt,
  });

  final String id;
  final String orderNumber;

  /// Local time; null if the server did not say.
  final DateTime? placedAt;
  final double subtotal;
  final double discountAmount;
  final double total;
}
