import 'dart:typed_data';

/// One row of the invoice, as it was bought.
class InvoiceLine {
  const InvoiceLine({
    required this.title,
    required this.publisher,
    required this.mrp,
    required this.price,
    required this.quantity,
  });

  final String title;
  final String publisher;

  /// List price per unit.
  final double mrp;

  /// What the customer paid per unit (the offer price, else [mrp]).
  final double price;
  final int quantity;

  double get total => ((price * quantity) * 100).round() / 100;

  /// How far [price] is below [mrp], in whole percent; 0 when it is not.
  int get discountPercent =>
      mrp > 0 && price < mrp ? (((mrp - price) / mrp) * 100).round() : 0;
}

/// A seller or a buyer on the invoice. Blank fields are left off the page.
class InvoiceParty {
  const InvoiceParty({
    required this.name,
    this.address = '',
    this.mobile = '',
    this.email = '',
  });

  final String name;
  final String address;
  final String mobile;
  final String email;
}

/// Everything the invoice prints — and nothing else. Both the A4 and the
/// thermal layout are drawn from this.
class InvoiceData {
  const InvoiceData({
    required this.orderNumber,
    required this.invoiceNumber,
    required this.date,
    required this.seller,
    required this.customer,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.total,
    this.logo,
  });

  final String orderNumber;
  final String invoiceNumber;

  /// Local time.
  final DateTime date;

  /// The signed-in publisher: "Sold By", and the signatory in the footer.
  final InvoiceParty seller;

  /// "Billing Address".
  final InvoiceParty customer;
  final List<InvoiceLine> lines;
  final double subtotal;

  /// Flat amount taken off the subtotal; 0 when none.
  final double discount;
  final double total;

  /// The publisher's logo (PNG, at most 500×100 px), or null.
  final Uint8List? logo;

  bool get hasDiscount => discount > 0;

  InvoiceData withSeller(InvoiceParty seller, Uint8List? logo) => InvoiceData(
    orderNumber: orderNumber,
    invoiceNumber: invoiceNumber,
    date: date,
    seller: seller,
    customer: customer,
    lines: lines,
    subtotal: subtotal,
    discount: discount,
    total: total,
    logo: logo,
  );
}
