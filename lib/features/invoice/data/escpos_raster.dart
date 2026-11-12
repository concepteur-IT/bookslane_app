import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Turns a picture of the invoice into ESC/POS bytes a thermal printer prints.
///
/// The invoice is drawn as an image (not sent as text) because ESC/POS text
/// modes cannot print ₹ or Bengali, and a picture also carries the logo. Every
/// ESC/POS printer understands the raster command `GS v 0`.
///
/// Sent in bands of [bandRows] rows: cheap printers have small buffers and
/// drop data from one huge image.
Uint8List escPosRaster(
  img.Image image, {
  int bandRows = 96,
  int feedLines = 4,
  bool cut = true,
}) {
  final width = image.width;
  final height = image.height;
  final bytesPerRow = (width + 7) ~/ 8;
  final out = BytesBuilder();

  out.add(const [0x1B, 0x40]); // ESC @  — initialise

  for (var top = 0; top < height; top += bandRows) {
    final rows = (top + bandRows <= height) ? bandRows : height - top;
    // GS v 0 m xL xH yL yH — m = 0: normal density.
    out.add([
      0x1D,
      0x76,
      0x30,
      0x00,
      bytesPerRow & 0xFF,
      bytesPerRow >> 8,
      rows & 0xFF,
      rows >> 8,
    ]);

    final band = Uint8List(bytesPerRow * rows);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < width; x++) {
        if (_isInk(image.getPixel(x, top + y))) {
          band[y * bytesPerRow + (x >> 3)] |= 0x80 >> (x & 7);
        }
      }
    }
    out.add(band);
  }

  if (feedLines > 0) out.add([0x1B, 0x64, feedLines]); // ESC d n — feed
  if (cut) out.add(const [0x1D, 0x56, 0x42, 0x00]); // GS V 66 0 — partial cut
  return out.toBytes();
}

/// Dark enough, and opaque enough, to be printed as a black dot.
bool _isInk(img.Pixel p) {
  if (p.a < 128) return false; // transparent = paper
  final luminance = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  return luminance < 160;
}
