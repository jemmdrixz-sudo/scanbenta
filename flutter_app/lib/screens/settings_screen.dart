import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/gemini_vision_service.dart';
import '../services/thermal_printer_service.dart';
import '../store.dart';
import 'print_preview_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({required this.store, super.key});

  final ScanBentaStore store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _storeNameController;

  @override
  void initState() {
    super.initState();
    _storeNameController = TextEditingController(text: widget.store.storeName);
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    super.dispose();
  }

  Future<void> _saveStoreName() async {
    await widget.store.setStoreName(_storeNameController.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    _message('Store name saved.');
  }

  Future<void> _editProduct([Product? existing]) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final brand = TextEditingController(text: existing?.brand ?? '');
    final size = TextEditingController(text: existing?.size ?? '');
    final price = TextEditingController(
      text: existing == null ? '' : existing.price.toStringAsFixed(2),
    );
    final barcode = TextEditingController(text: existing?.barcode ?? '');

    final saved = await showDialog<Product>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Add product' : 'Edit product'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Product name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: brand,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Brand'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: size,
                decoration: const InputDecoration(labelText: 'Size'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Price',
                  prefixText: '₱ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: barcode,
                decoration: const InputDecoration(labelText: 'Barcode'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsedPrice = double.tryParse(price.text.trim());
              if (name.text.trim().isEmpty || parsedPrice == null || parsedPrice < 0) {
                return;
              }
              Navigator.pop(
                context,
                Product(
                  id: existing?.id ??
                      'product-${DateTime.now().microsecondsSinceEpoch}',
                  name: name.text.trim(),
                  brand: brand.text.trim(),
                  size: size.text.trim(),
                  price: parsedPrice,
                  barcode: barcode.text.trim(),
                ),
              );
            },
            child: const Text('Save product'),
          ),
        ],
      ),
    );

    name.dispose();
    brand.dispose();
    size.dispose();
    price.dispose();
    barcode.dispose();
    if (saved != null) await widget.store.saveProduct(saved);
  }

  Future<void> _choosePrinter() async {
    try {
      final devices = await ThermalPrinterService.pairedDevices();
      if (!mounted) return;
      if (devices.isEmpty) {
        _message('Pair a thermal printer in Android Bluetooth settings first.');
        return;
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
                  'Choose a printer',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...devices.map(
                  (device) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.print_outlined,
                      color: AppColors.green,
                    ),
                    title: Text(device.name.isEmpty ? 'Thermal printer' : device.name),
                    subtitle: Text(device.macAdress),
                    onTap: () => Navigator.pop(context, device),
                  ),
                ),
                const Text(
                  'Printers must be paired in Android settings before they appear here.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected != null) {
        await widget.store.setPrinterAddress(selected.macAdress);
        if (mounted) _message('${selected.name} saved as your printer.');
      }
    } catch (error) {
      if (mounted) {
        _message(error.toString().replaceFirst('Bad state: ', ''));
      }
    }
  }

  void _openPriceList() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrintPreviewScreen(
          store: widget.store,
          items: const [],
          products: widget.store.alphabeticProducts,
          createdAt: DateTime.now(),
          isPriceList: true,
        ),
      ),
    );
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove product?'),
        content: Text('${product.name} will be removed from your saved products.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.store.deleteProduct(product.id);
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.store.alphabeticProducts;
    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(22, 22, 22, 7),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Settings',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(22, 0, 22, 16),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Your store, products, and printing options.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 21),
            sliver: SliverToBoxAdapter(child: _storeSettings()),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Saved products',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _editProduct(),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            sliver: SliverList.separated(
              itemCount: products.length,
              separatorBuilder: (_, __) => const Divider(
                height: 1,
                color: AppColors.line,
              ),
              itemBuilder: (context, index) => _ProductSettingRow(
                product: products[index],
                onEdit: () => _editProduct(products[index]),
                onDelete: () => _deleteProduct(products[index]),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
            sliver: SliverToBoxAdapter(
              child: OutlinedButton.icon(
                onPressed: _openPriceList,
                icon: const Icon(Icons.list_alt_outlined, size: 18),
                label: const Text('Print price list'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  side: const BorderSide(color: Color(0xFFB7E4C5)),
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 25),
            sliver: SliverToBoxAdapter(child: _recognitionNote()),
          ),
        ],
      ),
    );
  }

  Widget _storeSettings() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'STORE NAME',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 9,
              letterSpacing: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _storeNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'ScanBenta',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _saveStoreName(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _saveStoreName,
                tooltip: 'Save store name',
                icon: const Icon(Icons.check_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const Divider(height: 24, color: AppColors.line),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.bluetooth,
                  color: AppColors.green,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Thermal printer',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.store.printerAddress.isEmpty
                          ? 'No paired printer selected'
                          : widget.store.printerAddress,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _choosePrinter,
                child: Text(
                  widget.store.printerAddress.isEmpty ? 'Choose' : 'Change',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recognitionNote() {
    final configured = GeminiVisionService.apiKey.isNotEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3F5),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            configured ? Icons.auto_awesome : Icons.info_outline,
            color: configured ? AppColors.green : AppColors.muted,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  configured
                      ? 'Gemini photo recognition is enabled'
                      : 'Barcode scanning is ready',
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  configured
                      ? 'The API key is compiled into this build. Do not publish an unrestricted key in a public APK.'
                      : 'Add --dart-define=GEMINI_API_KEY=your_key when building to enable Gemini Vision fallback.',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductSettingRow extends StatelessWidget {
  const _ProductSettingRow({
    required this.product,
    required this.onEdit,
    required this.onDelete,
  });

  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final detail = [product.brand, product.size]
        .where((value) => value.isNotEmpty)
        .join('  ·  ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onEdit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail.isEmpty ? 'No brand or size' : detail,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            formatMoney(product.price),
            style: const TextStyle(
              color: AppColors.green,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.close_rounded, size: 17),
            color: AppColors.muted,
            tooltip: 'Remove product',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}