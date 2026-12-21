class Product {
  const Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.size,
    required this.price,
    this.barcode = '',
  });

  final String id;
  final String name;
  final String brand;
  final String size;
  final double price;
  final String barcode;

  Product copyWith({
    String? id,
    String? name,
    String? brand,
    String? size,
    double? price,
    String? barcode,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      size: size ?? this.size,
      price: price ?? this.price,
      barcode: barcode ?? this.barcode,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'size': size,
        'price': price,
        'barcode': barcode,
      };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        brand: json['brand'] as String? ?? '',
        size: json['size'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        barcode: json['barcode'] as String? ?? '',
      );
}

class CartLine {
  const CartLine({
    required this.productId,
    required this.name,
    required this.brand,
    required this.size,
    required this.unitPrice,
    required this.quantity,
  });

  final String productId;
  final String name;
  final String brand;
  final String size;
  final double unitPrice;
  final int quantity;

  double get total => unitPrice * quantity;

  CartLine copyWith({int? quantity}) => CartLine(
        productId: productId,
        name: name,
        brand: brand,
        size: size,
        unitPrice: unitPrice,
        quantity: quantity ?? this.quantity,
      );

  Map<String, dynamic> toJson() => {
        'productId': productId,
        'name': name,
        'brand': brand,
        'size': size,
        'unitPrice': unitPrice,
        'quantity': quantity,
      };

  factory CartLine.fromJson(Map<String, dynamic> json) => CartLine(
        productId: json['productId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        brand: json['brand'] as String? ?? '',
        size: json['size'] as String? ?? '',
        unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      );
}

class SaleRecord {
  const SaleRecord({
    required this.id,
    required this.createdAt,
    required this.items,
  });

  final String id;
  final DateTime createdAt;
  final List<CartLine> items;

  double get total => items.fold(0, (sum, item) => sum + item.total);

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((item) => item.toJson()).toList(),
      };

  factory SaleRecord.fromJson(Map<String, dynamic> json) => SaleRecord(
        id: json['id'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        items: (json['items'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(CartLine.fromJson)
            .toList(),
      );
}

String formatMoney(num value) => '₱${value.toStringAsFixed(2)}';

String formatDateTime(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final period = value.hour >= 12 ? 'PM' : 'AM';
  return '${months[value.month - 1]} ${value.day}, ${value.year}  $hour:$minute $period';
}