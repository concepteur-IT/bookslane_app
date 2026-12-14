import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/features/books/domain/isbn.dart';

/// Full-screen barcode scanner for a book's ISBN.
///
/// A book's ISBN is printed as an EAN-13 barcode (the "Bookland" 978/979
/// prefix), so only that is read. Anything that is not a valid ISBN, such as a
/// price barcode or a stray code in frame, is ignored and scanning carries on.
/// Pops with the canonical ISBN-13 on the first valid read, or with null if the
/// user backs out.
class IsbnScannerPage extends StatefulWidget {
  const IsbnScannerPage({super.key});

  /// Opens the scanner and resolves to the scanned ISBN-13, or null.
  static Future<String?> open(BuildContext context) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const IsbnScannerPage()),
    );
  }

  @override
  State<IsbnScannerPage> createState() => _IsbnScannerPageState();
}

class _IsbnScannerPageState extends State<IsbnScannerPage> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.ean13],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null) continue;
      final isbn = toIsbn13(raw);
      // Books only: ISBN-13s start 978 or 979.
      if (isbn == null || !(isbn.startsWith('978') || isbn.startsWith('979'))) {
        continue;
      }
      _done = true;
      Navigator.of(context).pop(isbn);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Scan the ISBN barcode'),
        actions: [
          IconButton(
            tooltip: 'Torch',
            icon: const Icon(Icons.flashlight_on_outlined),
            onPressed: _controller.toggleTorch,
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraError(error: error),
          ),
          // A frame to aim at: wide, because the barcode is.
          Center(
            child: Container(
              width: MediaQuery.sizeOf(context).width * 0.8,
              height: 140,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Point the camera at the barcode on the back cover. '
                  'It is the one with the digits starting 978 or 979.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium.copyWith(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});

  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(
          denied
              ? 'Camera access is off. Allow the camera for Bookslane in your '
                    "phone's settings to scan, or type the ISBN instead."
              : 'The camera could not be started. Type the ISBN instead.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyLarge.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
