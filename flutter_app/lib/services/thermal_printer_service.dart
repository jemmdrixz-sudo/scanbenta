import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../models.dart';

class ThermalPrinterService {
  static Future<List<BluetoothInfo>> pairedDevices() async {
    await _requestBluetoothPermissions();
    return PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<void> printReceipt({
    required String macAddress,
    required String storeName,
    required DateTime createdAt,
    required List<CartLine> items,
    required int paperWidth,
  }) async {
    await _requestBluetoothPermissions();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw StateError('Turn on Bluetooth, then try again.');
    }
    final connected =
        await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
    if (!connected) throw StateError('Could not connect to the printer.');

    try {
      final profile = await CapabilityProfile.load();
      final paper = paperWidth == 80 ? PaperSize.mm80 : PaperSize.mm58;
      final generator = Generator(paper, profile);
      final bytes = <int>[];
      bytes.addAll(generator.text(
        storeName,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          width: PosTextSize.size2,
          height: PosTextSize.size2,
        ),
      ));
      bytes.addAll(generator.text(
        formatDateTime(createdAt),
        styles: const PosStyles(align: PosAlign.center),
      ));
      bytes.addAll(generator.hr());
      for (final item in items) {
        bytes.addAll(generator.text('${item.quantity} x ${item.name}'));
        if (item.brand.isNotEmpty || item.size.isNotEmpty) {
          bytes.addAll(generator.text(
            [item.brand, item.size].where((value) => value.isNotEmpty).join(' / '),
            styles: const PosStyles(fontType: PosFontType.fontB),
          ));
        }
        // PHP is used here because common ESC/POS code pages cannot encode the peso glyph.
        bytes.addAll(generator.row([
          PosColumn(
            text: 'PHP ${item.unitPrice.toStringAsFixed(2)} each',
            width: 7,
          ),
          PosColumn(
            text: 'PHP ${item.total.toStringAsFixed(2)}',
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]));
      }
      bytes.addAll(generator.hr());
      final total = items.fold<double>(0, (sum, item) => sum + item.total);
      bytes.addAll(generator.text(
        'TOTAL PHP ${total.toStringAsFixed(2)}',
        styles: const PosStyles(
          bold: true,
          width: PosTextSize.size2,
          height: PosTextSize.size2,
        ),
      ));
      bytes.addAll(generator.feed(3));
      bytes.addAll(generator.cut());

      final written = await PrintBluetoothThermal.writeBytes(bytes);
      if (!written) throw StateError('The printer did not accept the receipt.');
    } finally {
      await PrintBluetoothThermal.disconnect;
    }
  }

  static Future<void> printPriceList({
    required String macAddress,
    required String storeName,
    required List<Product> products,
    required int paperWidth,
  }) async {
    await _requestBluetoothPermissions();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      throw StateError('Turn on Bluetooth, then try again.');
    }
    final connected =
        await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
    if (!connected) throw StateError('Could not connect to the printer.');

    try {
      final profile = await CapabilityProfile.load();
      final paper = paperWidth == 80 ? PaperSize.mm80 : PaperSize.mm58;
      final generator = Generator(paper, profile);
      final sorted = List<Product>.of(products)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final bytes = <int>[
        ...generator.text(
          storeName,
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
        ...generator.text(
          'PRODUCT PRICE LIST',
          styles: const PosStyles(align: PosAlign.center),
        ),
        ...generator.hr(),
      ];
      for (final product in sorted) {
        bytes.addAll(generator.text(product.name));
        bytes.addAll(generator.row([
          PosColumn(
            text: [product.brand, product.size]
                .where((value) => value.isNotEmpty)
                .join(' / '),
            width: 7,
            styles: const PosStyles(fontType: PosFontType.fontB),
          ),
          PosColumn(
            text: 'PHP ${product.price.toStringAsFixed(2)}',
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]));
      }
      bytes.addAll(generator.feed(3));
      bytes.addAll(generator.cut());
      final written = await PrintBluetoothThermal.writeBytes(bytes);
      if (!written) throw StateError('The printer did not accept the price list.');
    } finally {
      await PrintBluetoothThermal.disconnect;
    }
  }

  static Future<void> _requestBluetoothPermissions() async {
    if (!Platform.isAndroid) return;
    if (await PrintBluetoothThermal.isPermissionBluetoothGranted) return;
    final results = await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    if (results.values.any((status) => !status.isGranted)) {
      throw StateError('Allow Nearby devices permission to use Bluetooth printing.');
    }
  }
}