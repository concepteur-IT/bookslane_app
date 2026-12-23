import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/features/invoice/data/invoice_service.dart';
import 'package:bookslane_app/features/invoice/domain/invoice.dart';
import 'package:bookslane_app/features/invoice/presentation/invoice_sheet.dart';
import 'package:bookslane_app/features/orders/domain/entities/order_record.dart';

/// The invoice for an order that was placed earlier — same numbering as the one
/// offered right after checkout.
///
/// Orders placed before lines kept the MRP and publisher show the paid price as
/// the MRP and leave the publisher blank. The totals are the order's own.
InvoiceData invoiceForOrder(OrderRecord order) => InvoiceData(
  orderNumber: order.orderNumber,
  invoiceNumber: 'IN-${order.id}',
  date: order.placedAt,
  // Filled in by InvoiceService.prepare.
  seller: const InvoiceParty(name: ''),
  customer: InvoiceParty(
    name: order.customer?.name ?? '',
    address: order.customer?.address ?? '',
    mobile: order.customer?.mobile ?? '',
    email: order.customer?.email ?? '',
  ),
  lines: [
    for (final line in order.items)
      InvoiceLine(
        title: line.title.isEmpty ? line.bookId : line.title,
        publisher: line.publisher,
        mrp: line.mrp ?? line.unitPrice,
        price: line.unitPrice,
        quantity: line.quantity,
      ),
  ],
  subtotal: order.subtotal,
  discount: order.discountAmount,
  total: order.total,
);

/// Share or print [order]'s invoice.
Future<void> showOrderInvoice(BuildContext context, OrderRecord order) =>
    showInvoiceSheet(
      context,
      draft: invoiceForOrder(order),
      service: context.read<InvoiceService>(),
    );
