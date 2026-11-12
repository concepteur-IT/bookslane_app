import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'package:bookslane_app/features/invoice/domain/printer.dart';

/// The Bluetooth side of printing, behind an interface so it can be faked.
abstract interface class BluetoothPrinter {
  Future<List<PrinterDevice>> pairedPrinters();

  /// Connects, sends [bytes], disconnects. Throws [PrinterFailure].
  Future<void> send(PrinterDevice device, List<int> bytes);
}

/// Classic Bluetooth (SPP) thermal printers — the common kind — through the
/// `print_bluetooth_thermal` plugin. The plugin asks for the Bluetooth
/// permission itself the first time it is needed.
class PluginBluetoothPrinter implements BluetoothPrinter {
  const PluginBluetoothPrinter();

  /// Small writes with a pause: printer buffers are tiny and overrun if fed a
  /// whole receipt at once.
  static const _chunk = 1024;
  static const _pause = Duration(milliseconds: 40);

  Future<void> _ensureReady() async {
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw const PrinterFailure('Bluetooth is off. Turn it on and try again.');
    }
  }

  @override
  Future<List<PrinterDevice>> pairedPrinters() async {
    await _ensureReady();
    final paired = await PrintBluetoothThermal.pairedBluetooths;
    return [
      for (final p in paired) PrinterDevice(name: p.name, address: p.macAdress),
    ];
  }

  @override
  Future<void> send(PrinterDevice device, List<int> bytes) async {
    await _ensureReady();

    if (await PrintBluetoothThermal.connectionStatus) {
      await PrintBluetoothThermal.disconnect;
    }
    final connected = await PrintBluetoothThermal.connect(
      macPrinterAddress: device.address,
    );
    if (!connected) {
      throw PrinterFailure(
        'Could not connect to ${device.name}. Is it switched on and in range?',
      );
    }

    try {
      for (var i = 0; i < bytes.length; i += _chunk) {
        final end = i + _chunk < bytes.length ? i + _chunk : bytes.length;
        final ok = await PrintBluetoothThermal.writeBytes(
          bytes.sublist(i, end),
        );
        if (!ok) throw const PrinterFailure('The printer stopped responding.');
        await Future<void>.delayed(_pause);
      }
      // Let the last bytes leave before the link is dropped.
      await Future<void>.delayed(const Duration(milliseconds: 400));
    } finally {
      await PrintBluetoothThermal.disconnect;
    }
  }
}
