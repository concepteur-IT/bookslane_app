import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:bookslane_app/features/invoice/data/escpos_raster.dart';

img.Image _canvas(int w, int h, {bool black = false}) {
  final image = img.Image(width: w, height: h, numChannels: 4);
  img.fill(
    image,
    color: img.ColorRgba8(
      black ? 0 : 255,
      black ? 0 : 255,
      black ? 0 : 255,
      255,
    ),
  );
  return image;
}

void main() {
  test('frames the picture with init, GS v 0 raster, feed and cut', () {
    final bytes = escPosRaster(_canvas(16, 2), feedLines: 3);
    expect(bytes.sublist(0, 2), [0x1B, 0x40]);
    // GS v 0, m=0, 2 bytes/row, 2 rows
    expect(bytes.sublist(2, 10), [0x1D, 0x76, 0x30, 0x00, 2, 0, 2, 0]);
    expect(bytes.sublist(bytes.length - 7), [
      0x1B,
      0x64,
      3,
      0x1D,
      0x56,
      0x42,
      0x00,
    ]);
  });

  test(
    'black pixels become set bits, MSB first; white and transparent do not',
    () {
      final image = _canvas(8, 1);
      image.setPixelRgba(0, 0, 0, 0, 0, 255); // leftmost: black
      image.setPixelRgba(7, 0, 0, 0, 0, 255); // rightmost: black
      image.setPixelRgba(3, 0, 0, 0, 0, 0); // transparent black → paper
      final bytes = escPosRaster(image, feedLines: 0, cut: false);
      expect(bytes[10], 0x81); // 1000 0001
    },
  );

  test('pads a width that is not a multiple of 8 and splits tall images into bands', () {
    final bytes = escPosRaster(
      _canvas(10, 250, black: true),
      bandRows: 100,
      feedLines: 0,
      cut: false,
    );
    // 3 bands (100,100,50), each: 8-byte header + 2 bytes/row * rows
    expect(bytes.length, 2 + (8 + 200) + (8 + 200) + (8 + 100));
    // every set bit stays inside the 10 real columns: last byte of a row = 11000000
    expect(bytes[2 + 8 + 1], 0xC0);
  });
}
