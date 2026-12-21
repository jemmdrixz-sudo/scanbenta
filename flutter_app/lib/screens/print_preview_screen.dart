import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/receipt_service.dart';
import '../services/thermal_printer_service.dart';
import '../store.dart';

class PrintPreviewScreen extends StatefulWidget {
  const PrintPreviewScreen({
    required this.store,
    required this.items,
    required this.products,
    required this.createdAt,
    this.isPriceList = false,
    super.key,
  });

  final ScanBentaStore store;
  final List<CartLine> items;
  final List<Product> products;
  final DateTime createdAt;
  final bool isPriceList;

  @override
  State<PrintPreviewScreen> createState() => _PrintPreviewScreenState();
}

class _PrintPreviewScreenState extends State<PrintPreviewScreen> {
  int _paperWidth = 58;
  bool _working = false;

  Future<Uint8List> _buildPdf() async {
    if (widget.isPriceList) {
      return ReceiptService.priceListPdf(
        storeName: widget.store.storeName,
        products: widget.products,
      );
    }
    return ReceiptService.receiptPdf(
      storeName: widget.store.storeName,
      createdAt: widget.createdAt,
      items: widget.items,
    );
  }

  Future<void> _printA4() async {
    await _runAction(() async {
      await Printing.layoutPdf(
        name: widget.isPriceList ? 'ScanBenta price list' : 'ScanBenta receipt',
        onLayout: (_) => _buildPdf(),
      );
    });
  }

  Future<void> _sharePdf() async {
    await _runAction(() async {
      final bytes = await _buildPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: widget.isPriceList
            ? 'scanbenta-price-list.pdf'
            : 'scanbenta-receipt.pdf',
      );
    });
  }

  Future<void> _printThermal() async {
    await _runAction(() async {
      final macAddress = await _choosePrinter();
      if (macAddress == null) return;
      if (widget.isPriceList) {
        await ThermalPrinterService.printPriceList(
          macAddress: macAddress,
          storeName: widget.store.storeName,
          products: widget.products,
          paperWidth: _paperWidth,
        );
      } else {
        await ThermalPrinterService.printReceipt(
          macAddress: macAddress,
          storeName: widget.store.storeName,
          createdAt: widget.createdAt,
          items: widget.items,
          paperWidth: _paperWidth,
        );
      }
      if (mounted) _showMessage('Sent to Bluetooth printer.');
    });
  }

  Future<String?> _choosePrinter() async {
    final devices = await ThermalPrinterService.pairedDevices();
    if (!mounted) return null;
    if (devices.isEmpty) {
      _showMessage('Pair your thermal printer in Android Bluetooth settings first.');
      return null;
    }
    for (final device in devices) {
      if (device.macAdress == widget.store.printerAddress) {
        return device.macAdress;
      }
    }

    final selected = await showModalBottomSheet<BluetoothInfo>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose a paired printer',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ...devices.map(
                (device) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.print_outlined,
                    color: AppColors.green,
                  ),
                  title: Text(device.name.isEmpty ? 'Thermal printer' : device.name),
                  subtitle: Text(device.macAdress),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, device),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Most 58 mm and 80 mm receipt printers use Bluetooth Classic. '
                'Pair the printer in Android settings before printing.',
                style: TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected == null) return null;
    await widget.store.setPrinterAddress(selected.macAdress);
    return selected.macAdress;
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(widget.isPriceList ? 'Price list preview' : 'Print preview'),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
              child: Column(
                children: [
                  _paperControls(),
                  const SizedBox(height: 15),
                  _receiptPaper(),
                  const SizedBox(height: 14),
                  Text(
                    widget.isPriceList
                        ? 'Alphabetical list of all saved products'
                        : 'A4 export, system print dialog, or thermal receipt',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          _actionButtons(),
        ],
      ),
    );
  }

  Widget _paperControls() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'THERMAL PAPER',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              letterSpacing: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 58, label: Text('58 mm')),
            ButtonSegment(value: 80, label: Text('80 mm')),
          ],
          selected: {_paperWidth},
          showSelectedIcon: false,
          onSelectionChanged: (values) => setState(() => _paperWidth = values.first),
          style: ButtonStyle(
            visualDensity: VisualDensity.compact,
            textStyle: const WidgetStatePropertyAll(
              TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? const Color(0xFFEAF6EE)
                  : Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _receiptPaper() {
    final products = List<Product>.of(widget.products)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final total = widget.items.fold<double>(0, (sum, item) => sum + item.total);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            widget.store.storeName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            widget.isPriceList
                ? 'PRODUCT PRICE LIST'
                : formatDateTime(widget.createdAt),
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 19),
          const Divider(height: 1, color: AppColors.line),
          if (widget.isPriceList) ...[
            const SizedBox(height: 12),
            ...products.map(_priceListRow),
          ] else ...[
            const SizedBox(height: 12),
            _receiptHeader(),
            const SizedBox(height: 7),
            ...widget.items.map(_receiptItemRow),
            const SizedBox(height: 3),
            const Divider(height: 1, color: AppColors.line),
            const SizedBox(height: 11),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'TOTAL',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 12,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  formatMoney(total),
                  style: const TextStyle(
                    color: AppColors.green,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Text(
            widget.isPriceList
                ? '${products.length} products'
                : 'Thank you for shopping with us',
            style: const TextStyle(color: AppColors.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }

  Widget _receiptHeader() {
    return const Row(
      children: [
        Expanded(
          flex: 5,
          child: Text(
            'PRODUCT',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: Text(
            'QTY',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            'EACH',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            'TOTAL',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _receiptItemRow(CartLine item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              item.name,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${item.quantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.navy, fontSize: 10),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              formatMoney(item.unitPrice),
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.navy, fontSize: 9),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              formatMoney(item.total),
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceListRow(Product product) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (product.brand.isNotEmpty || product.size.isNotEmpty)
                  Text(
                    [product.brand, product.size]
                        .where((value) => value.isNotEmpty)
                        .join('  ·  '),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 9,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            formatMoney(product.price),
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 13, 18, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _working ? null : _printA4,
                icon: _working
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.print_outlined, size: 18),
                label: const Text('Print A4 / Android dialog'),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _working ? null : _printThermal,
                    icon: const Icon(Icons.bluetooth, size: 17),
                    label: const Text('Bluetooth'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: const BorderSide(color: AppColors.line),
                      minimumSize: const Size(40, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _working ? null : _sharePdf,
                    icon: const Icon(Icons.share_outlined, size: 17),
                    label: const Text('Share PDF'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: const BorderSide(color: AppColors.line),
                      minimumSize: const Size(40, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}