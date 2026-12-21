import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models.dart';
import '../store.dart';
import 'print_preview_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({required this.store, super.key});

  final ScanBentaStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sales',
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Review your current list and past receipts.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (store.cart.isNotEmpty)
                    IconButton.filledTonal(
                      tooltip: 'Print current receipt',
                      onPressed: () => _openReceiptPreview(
                        context,
                        store,
                        List<CartLine>.of(store.cart),
                        DateTime.now(),
                      ),
                      icon: const Icon(Icons.print_outlined),
                      style: IconButton.styleFrom(
                        foregroundColor: AppColors.green,
                        backgroundColor: const Color(0xFFEAF6EE),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Current list',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (store.cart.isNotEmpty)
                    Text(
                      '${store.cartQuantity} items',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (store.cart.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 18),
              sliver: SliverToBoxAdapter(child: _EmptyCurrentList()),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
              sliver: SliverList.separated(
                itemCount: store.cart.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  color: AppColors.line,
                ),
                itemBuilder: (context, index) => _CartItemRow(
                  item: store.cart[index],
                  onDecrease: () => store.changeQuantity(
                    store.cart[index].productId,
                    -1,
                  ),
                  onIncrease: () => store.changeQuantity(
                    store.cart[index].productId,
                    1,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
              sliver: SliverToBoxAdapter(
                child: _CurrentTotal(
                  total: store.cartTotal,
                  onPrint: () => _openReceiptPreview(
                    context,
                    store,
                    List<CartLine>.of(store.cart),
                    DateTime.now(),
                  ),
                  onFinish: () => _finishSale(context, store),
                ),
              ),
            ),
          ],
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(22, 15, 22, 11),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recent receipts',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${store.sales.length} saved',
                    style: const TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          if (store.sales.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 20),
              sliver: SliverToBoxAdapter(child: _NoReceipts()),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
              sliver: SliverList.separated(
                itemCount: store.sales.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (context, index) {
                  final sale = store.sales[index];
                  return _SaleRow(
                    sale: sale,
                    onTap: () => _openReceiptPreview(
                      context,
                      store,
                      sale.items,
                      sale.createdAt,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  static Future<void> _openReceiptPreview(
    BuildContext context,
    ScanBentaStore store,
    List<CartLine> items,
    DateTime createdAt,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrintPreviewScreen(
          store: store,
          items: items,
          products: const [],
          createdAt: createdAt,
        ),
      ),
    );
  }

  static Future<void> _finishSale(
    BuildContext context,
    ScanBentaStore store,
  ) async {
    await store.finishSale();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sale saved to recent receipts'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _EmptyCurrentList extends StatelessWidget {
  const _EmptyCurrentList();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: const Row(
        children: [
          Icon(Icons.qr_code_scanner_rounded, color: AppColors.green, size: 23),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Scan a product to start a new list.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartItemRow extends StatelessWidget {
  const _CartItemRow({
    required this.item,
    required this.onIncrease,
    required this.onDecrease,
  });

  final CartLine item;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF6EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: AppColors.green,
              size: 19,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatMoney(item.unitPrice)} each',
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          _QuantityButton(icon: Icons.remove, onTap: onDecrease),
          SizedBox(
            width: 27,
            child: Text(
              '${item.quantity}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          _QuantityButton(icon: Icons.add, onTap: onIncrease),
          const SizedBox(width: 8),
          SizedBox(
            width: 75,
            child: Text(
              formatMoney(item.total),
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.navy,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: const Color(0xFFF0F3F5),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 15, color: AppColors.navy),
      ),
    );
  }
}

class _CurrentTotal extends StatelessWidget {
  const _CurrentTotal({
    required this.total,
    required this.onPrint,
    required this.onFinish,
  });

  final double total;
  final VoidCallback onPrint;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'TOTAL',
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                formatMoney(total),
                style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onPrint,
                  icon: const Icon(Icons.print_outlined, size: 17),
                  label: const Text('Print'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.green,
                    side: const BorderSide(color: Color(0xFFB7E4C5)),
                    minimumSize: const Size(40, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: ElevatedButton(
                  onPressed: onFinish,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(40, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text('Finish sale'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoReceipts extends StatelessWidget {
  const _NoReceipts();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 22, top: 2),
      child: Text(
        'Finished sales will appear here.',
        style: TextStyle(color: AppColors.muted, fontSize: 12),
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({required this.sale, required this.onTap});

  final SaleRecord sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quantity = sale.items.fold<int>(0, (sum, item) => sum + item.quantity);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F4F6),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.receipt_outlined,
                  color: AppColors.navy,
                  size: 18,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatDateTime(sale.createdAt),
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$quantity items',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                formatMoney(sale.total),
                style: const TextStyle(
                  color: AppColors.navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.muted, size: 19),
            ],
          ),
        ),
      ),
    );
  }
}