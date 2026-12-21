import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models.dart';

class ReceiptService {
  static Future<Uint8List> receiptPdf({
    required String storeName,
    required DateTime createdAt,
    required List<CartLine> items,
  }) async {
    final document = pw.Document();
    final regular = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    final theme = pw.ThemeData.withFont(base: regular, bold: bold);

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(42),
        theme: theme,
        build: (context) => [
          pw.Center(
            child: pw.Text(
              storeName,
              style: pw.TextStyle(font: bold, fontSize: 22),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Center(
            child: pw.Text(
              formatDateTime(createdAt),
              style: pw.TextStyle(font: regular, fontSize: 10),
            ),
          ),
          pw.SizedBox(height: 24),
          _tableHeader(bold),
          pw.Divider(color: PdfColors.grey500),
          ...items.map((item) => _receiptRow(item, regular)),
          pw.Divider(color: PdfColors.grey500),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('TOTAL', style: pw.TextStyle(font: bold, fontSize: 17)),
              pw.Text(
                formatMoney(items.fold<double>(0, (sum, item) => sum + item.total)),
                style: pw.TextStyle(font: bold, fontSize: 24),
              ),
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Center(
            child: pw.Text(
              'Thank you for shopping with us',
              style: pw.TextStyle(font: regular, fontSize: 10),
            ),
          ),
        ],
      ),
    );
    return document.save();
  }

  static Future<Uint8List> priceListPdf({
    required String storeName,
    required List<Product> products,
  }) async {
    final document = pw.Document();
    final regular = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    final sorted = List<Product>.of(products)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(42),
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              storeName,
              style: pw.TextStyle(font: bold, fontSize: 22),
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Center(
            child: pw.Text(
              'PRODUCT PRICE LIST',
              style: pw.TextStyle(font: bold, fontSize: 11),
            ),
          ),
          pw.SizedBox(height: 24),
          pw.Row(
            children: [
              pw.Expanded(child: pw.Text('PRODUCT', style: pw.TextStyle(font: bold))),
              pw.SizedBox(
                width: 120,
                child: pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text('PRICE', style: pw.TextStyle(font: bold)),
                ),
              ),
            ],
          ),
          pw.Divider(color: PdfColors.grey500),
          ...sorted.map((product) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 8),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(product.name, style: pw.TextStyle(font: regular)),
                          if (product.brand.isNotEmpty || product.size.isNotEmpty)
                            pw.Text(
                              [product.brand, product.size]
                                  .where((value) => value.isNotEmpty)
                                  .join('  ·  '),
                              style: pw.TextStyle(
                                font: regular,
                                fontSize: 9,
                                color: PdfColors.grey700,
                              ),
                            ),
                        ],
                      ),
                    ),
                    pw.SizedBox(
                      width: 120,
                      child: pw.Align(
                        alignment: pw.Alignment.centerRight,
                        child: pw.Text(
                          formatMoney(product.price),
                          style: pw.TextStyle(font: bold),
                        ),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
    return document.save();
  }

  static pw.Widget _tableHeader(pw.Font bold) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 7),
        child: pw.Row(
          children: [
            pw.Expanded(flex: 5, child: pw.Text('ITEM', style: pw.TextStyle(font: bold))),
            pw.Expanded(child: pw.Text('QTY', style: pw.TextStyle(font: bold))),
            pw.Expanded(flex: 2, child: pw.Text('EACH', style: pw.TextStyle(font: bold))),
            pw.Expanded(flex: 2, child: pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text('TOTAL', style: pw.TextStyle(font: bold)),
            )),
          ],
        ),
      );

  static pw.Widget _receiptRow(CartLine item, pw.Font regular) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 9),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 5,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(item.name, style: pw.TextStyle(font: regular)),
                  if (item.brand.isNotEmpty || item.size.isNotEmpty)
                    pw.Text(
                      [item.brand, item.size]
                          .where((value) => value.isNotEmpty)
                          .join('  ·  '),
                      style: pw.TextStyle(
                        font: regular,
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                ],
              ),
            ),
            pw.Expanded(child: pw.Text('${item.quantity}', style: pw.TextStyle(font: regular))),
            pw.Expanded(
              flex: 2,
              child: pw.Text(formatMoney(item.unitPrice), style: pw.TextStyle(font: regular)),
            ),
            pw.Expanded(
              flex: 2,
              child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text(formatMoney(item.total), style: pw.TextStyle(font: regular)),
              ),
            ),
          ],
        ),
      );
}