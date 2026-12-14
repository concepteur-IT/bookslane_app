import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/features/books/domain/entities/book_form_options.dart';
import 'package:bookslane_app/features/products/domain/entities/product_draft.dart';
import 'package:bookslane_app/features/products/presentation/pages/add_product_page.dart';

Future<XFile?> _pick(ImageSource _) async => XFile.fromData(
  Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    1,
    8,
    6,
    0,
    0,
    0,
    31,
    21,
    196,
    137,
    0,
    0,
    0,
    13,
    73,
    68,
    65,
    84,
    120,
    218,
    99,
    100,
    96,
    248,
    95,
    15,
    0,
    2,
    135,
    1,
    128,
    235,
    71,
    186,
    146,
    0,
    0,
    0,
    0,
    73,
    69,
    78,
    68,
    174,
    66,
    96,
    130,
  ]),
  name: 'a.png',
  mimeType: 'image/png',
);

Future<void> _addImage(WidgetTester t) async {
  await t.ensureVisible(find.byKey(const Key('add-image')));
  await t.tap(find.byKey(const Key('add-image')));
  await t.pumpAndSettle();
  await t.tap(find.text('Choose from gallery'));
  await t.pumpAndSettle();
}

void main() {
  void tall(WidgetTester t) {
    t.view.physicalSize = const Size(900, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('submitting an empty form shows errors, including the image', (
    t,
  ) async {
    tall(t);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        home: AddProductPage(
          loadCategories: () async => const [
            BookCategory(id: 967, name: 'Literature'),
          ],
          imagePicker: _pick,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('ADD BOOK'));
    await t.tap(find.text('ADD BOOK'));
    await t.pumpAndSettle();
    expect(find.text('ISBN must be 10 or 13 digits'), findsNothing);
    expect(find.text('Please enter the name'), findsNWidgets(2));
    expect(find.text('Please enter the ISBN'), findsNothing);
    expect(find.text('Add at least 1 image'), findsOneWidget);
  });

  testWidgets('at most three images can be added', (t) async {
    tall(t);
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        supportedLocales: FlutterQuillLocalizations.supportedLocales,
        home: AddProductPage(
          loadCategories: () async => const [],
          imagePicker: _pick,
        ),
      ),
    );
    await t.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await _addImage(t);
    }
    expect(find.byKey(const Key('add-image')), findsNothing);
    expect(find.textContaining('3/3'), findsOneWidget);
  });

  test('multipart fields match what app-api expects', () {
    final draft = ProductDraft(
      isbn: '',
      name: 'Faulkner’s Treatment of Women',
      resourceName: 'Dr. Vibha Manoj Sharma',
      resourceType: ResourceType.editedBy,
      categoryId: 967,
      language: 'EN',
      price: 200,
      quantity: 20,
      pageNumber: 180,
      images: const [],
    );
    final f = draft.toFields();
    expect(f.containsKey('isbn'), isFalse); // optional, so omitted when empty
    expect(f['resource_type'], 'edited_by');
    expect(f['language'], 'EN');
    expect(f['category'], '967');
    expect(f['page_number'], '180');
    expect(f.containsKey('sub_category'), isFalse);
    expect(f.keys.any((k) => k.startsWith('seo')), isFalse);
    // The form no longer asks for an offered price: none is sent, so app-api
    // stores 0 for a new book and leaves an edited one's alone.
    expect(f.containsKey('offered_price'), isFalse);
  });
}
