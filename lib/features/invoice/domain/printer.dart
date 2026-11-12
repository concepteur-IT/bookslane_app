/// A Bluetooth printer the phone is paired with.
class PrinterDevice {
  const PrinterDevice({required this.name, required this.address});

  final String name;

  /// Bluetooth MAC address.
  final String address;

  @override
  bool operator ==(Object other) =>
      other is PrinterDevice && other.address == address;

  @override
  int get hashCode => address.hashCode;
}

/// The printer to use, and how wide its paper is — remembered between orders.
class PrinterSettings {
  const PrinterSettings({required this.device, this.paperMm = 80});

  final PrinterDevice device;

  /// Roll width: 58 or 80.
  final int paperMm;

  /// Printable width, which is narrower than the roll: 48 mm on 58 mm paper,
  /// 72 mm on 80 mm paper (384 and 576 dots at 203 dpi).
  double get printableMm => paperMm == 58 ? 48 : 72;
}

/// Why printing did not happen, phrased for the user.
class PrinterFailure implements Exception {
  const PrinterFailure(this.message);

  final String message;

  @override
  String toString() => 'PrinterFailure: $message';
}
