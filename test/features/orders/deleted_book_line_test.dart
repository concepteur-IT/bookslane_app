import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bookslane_app/features/orders/data/models/order_models.dart';
import 'package:bookslane_app/features/orders/presentation/widgets/order_card.dart';
import 'package:bookslane_app/features/orders/presentation/widgets/order_details_dialog.dart';

Map<String, dynamic> _json({required bool deleted, bool? flag}) => {
  'id': '1',
  'order_number': 'BL-1',
  'status': 'placed',
  'subtotal': 100,
  'discount_amount': 0,
  'total': 100,
  'item_count': 1,
  'placed_at': '2026-09-01T10:00:00.000Z',
  'items': [
    {
      'book_id': 'store-7',
      'source': 'store',
      'title': 'Gone Book',
      'unit_price': 100,
      'quantity': 1,
      'line_total': 100,
      if (flag != false) 'book_deleted': deleted,
    },
  ],
};

void main() {
  test('book_deleted comes through; a server that does not send it means "not deleted"', () {
    expect(
      orderRecordFromJson(_json(deleted: true)).items.single.isDeleted,
      isTrue,
    );
    expect(
      orderRecordFromJson(_json(deleted: false)).items.single.isDeleted,
      isFalse,
    );
    expect(
      orderRecordFromJson(_json(deleted: false, flag: false))
          .items
          .single
          .isDeleted,
      isFalse,
    );
  });

  testWidgets('the order list says a deleted book has been deleted', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderCard(
            order: orderRecordFromJson(_json(deleted: true)),
            onTap: () {},
          ),
        ),
      ),
    );
    // The line still shows what was bought...
    expect(find.text('Gone Book'), findsOneWidget);
    expect(find.text('× 1'), findsOneWidget);
    // ...and that the book itself is gone.
    expect(find.text('This book has been deleted.'), findsOneWidget);
  });

  testWidgets('a book that still exists shows no notice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrderCard(
            order: orderRecordFromJson(_json(deleted: false)),
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('This book has been deleted.'), findsNothing);
  });

  testWidgets(
    'the order details say it too, keeping title, price and quantity',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => OrderDetailsDialog.show(
                context,
                orderRecordFromJson(_json(deleted: true)),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Gone Book'), findsOneWidget);
      expect(find.textContaining('1 ×'), findsOneWidget);
      expect(find.text('This book has been deleted.'), findsOneWidget);
    },
  );
}
