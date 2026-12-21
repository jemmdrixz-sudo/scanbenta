import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class ScanBentaStore extends ChangeNotifier {
  static const _productsKey = 'scanbenta.products.v1';
  static const _cartKey = 'scanbenta.cart.v1';
  static const _salesKey = 'scanbenta.sales.v1';

  List<Product> products = [];
  List<CartLine> cart = [];
  List<SaleRecord> sales = [];
  String storeName = 'ScanBenta';
  String printerAddress = '';

  double get cartTotal => cart.fold(0, (sum, item) => sum + item.total);
  int get cartQuantity => cart.fold(0, (sum, item) => sum + item.quantity);

  List<Product> get alphabeticProducts => List<Product>.of(products)
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    storeName = prefs.getString('scanbenta.storeName') ?? 'ScanBenta';
    printerAddress = prefs.getString('scanbenta.printerAddress') ?? '';

    final savedProducts = prefs.getString(_productsKey);
    if (savedProducts == null) {
      products = const [
        Product(
          id: 'coca-cola-1l',
          name: 'Coca-Cola 1L',
          brand: 'Coca-Cola',
          size: '1 L',
          price: 75,
        ),
        Product(
          id: 'lucky-me-pancit',
          name: 'Lucky Me Pancit',
          brand: 'Lucky Me',
          size: 'Original',
          price: 15,
        ),
        Product(
          id: 'kopiko-brown',
          name: 'Kopiko Brown',
          brand: 'Kopiko',
          size: 'Sachet',
          price: 12,
        ),
      ];
    } else {
      products = _decodeList(savedProducts, Product.fromJson);
    }

    cart = _decodeList(prefs.getString(_cartKey), CartLine.fromJson);
    sales = _decodeList(prefs.getString(_salesKey), SaleRecord.fromJson);
    notifyListeners();
  }

  List<T> _decodeList<T>(String? value, T Function(Map<String, dynamic>) parse) {
    if (value == null || value.isEmpty) return [];
    try {
      final decoded = jsonDecode(value) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(parse)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Product? findByBarcode(String barcode) {
    final normalized = barcode.trim();
    if (normalized.isEmpty) return null;
    for (final product in products) {
      if (product.barcode.trim() == normalized) return product;
    }
    return null;
  }

  Product? matchCandidate({
    required String name,
    String brand = '',
    String size = '',
  }) {
    final candidateName = _normalize(name);
    final candidateBrand = _normalize(brand);
    if (candidateName.isEmpty) return null;

    for (final product in products) {
      final productName = _normalize(product.name);
      final productText =
          _normalize('${product.name} ${product.brand} ${product.size}');
      final nameMatches = productName == candidateName ||
          productName.contains(candidateName) ||
          candidateName.contains(productName) ||
          productText.contains(candidateName);
      final brandMatches = candidateBrand.isEmpty ||
          _normalize(product.brand).contains(candidateBrand) ||
          candidateBrand.contains(_normalize(product.brand));
      if (nameMatches && brandMatches) return product;
    }
    return null;
  }

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  Future<void> addToCart(Product product) async {
    final savedIndex = products.indexWhere((item) => item.id == product.id);
    if (savedIndex == -1) {
      products.add(product);
    } else {
      products[savedIndex] = product;
    }

    final cartIndex = cart.indexWhere((item) => item.productId == product.id);
    if (cartIndex == -1) {
      cart.add(CartLine(
        productId: product.id,
        name: product.name,
        brand: product.brand,
        size: product.size,
        unitPrice: product.price,
        quantity: 1,
      ));
    } else {
      cart[cartIndex] = cart[cartIndex].copyWith(
        quantity: cart[cartIndex].quantity + 1,
      );
    }
    await _commit();
  }

  Future<void> changeQuantity(String productId, int delta) async {
    final index = cart.indexWhere((item) => item.productId == productId);
    if (index == -1) return;
    final updatedQuantity = cart[index].quantity + delta;
    if (updatedQuantity <= 0) {
      cart.removeAt(index);
    } else {
      cart[index] = cart[index].copyWith(quantity: updatedQuantity);
    }
    await _commit();
  }

  Future<void> clearCart() async {
    cart = [];
    await _commit();
  }

  Future<void> finishSale() async {
    if (cart.isEmpty) return;
    sales.insert(
      0,
      SaleRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        createdAt: DateTime.now(),
        items: List<CartLine>.of(cart),
      ),
    );
    if (sales.length > 40) sales = sales.take(40).toList();
    cart = [];
    await _commit();
  }

  Future<void> saveProduct(Product product) async {
    final index = products.indexWhere((item) => item.id == product.id);
    if (index == -1) {
      products.add(product);
    } else {
      products[index] = product;
    }
    await _commit();
  }

  Future<void> deleteProduct(String productId) async {
    products.removeWhere((item) => item.id == productId);
    await _commit();
  }

  Future<void> setStoreName(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    storeName = trimmed;
    await _commit();
  }

  Future<void> setPrinterAddress(String value) async {
    printerAddress = value;
    await _commit();
  }

  Future<void> _commit() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _productsKey,
      jsonEncode(products.map((item) => item.toJson()).toList()),
    );
    await prefs.setString(
      _cartKey,
      jsonEncode(cart.map((item) => item.toJson()).toList()),
    );
    await prefs.setString(
      _salesKey,
      jsonEncode(sales.map((item) => item.toJson()).toList()),
    );
    await prefs.setString('scanbenta.storeName', storeName);
    await prefs.setString('scanbenta.printerAddress', printerAddress);
  }
}