import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../config.dart';
import '../models/receipt.dart';
import 'format.dart';

/// PDF nota pesanan (paket pdf, font PlusJakartaSans dari aset).
Future<Uint8List> buatPdfNota(ReceiptData r) async {
  final base = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'),
  );
  final tebalFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'),
  );
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: base, bold: tebalFont),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text(
          kStoreName,
          style: const pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(kStoreAddress, style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 8),
        pw.Text(
          'No: ${r.invoice} · ${formatTanggal(r.time)}',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.Text(
          'Pelanggan: ${r.customer}',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 10),
        pw.TableHelper.fromTextArray(
          headers: const ['Produk', 'Qty', 'Harga', 'Total'],
          data: [
            for (final l in r.lines)
              [l.name, '${l.qty}', rupiah(l.price), rupiah(l.total)],
          ],
          headerStyle: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 9),
        ),
        pw.SizedBox(height: 8),
        _baris('Subtotal', rupiah(r.subtotal)),
        _baris(
          'Ongkir · ${r.shippingPackage}',
          r.shippingCost == 0 ? 'Gratis' : rupiah(r.shippingCost),
        ),
        _baris('TOTAL', rupiah(r.total), tebal: true),
        pw.SizedBox(height: 8),
        pw.Text(
          'Paket: ${r.shippingPackage} (${r.shippingEta})',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.Text('Tujuan: ${r.destination}', style: const pw.TextStyle(fontSize: 10)),
        pw.Text('Alamat: ${r.address}', style: const pw.TextStyle(fontSize: 10)),
        pw.Text('Metode: ${r.method}', style: const pw.TextStyle(fontSize: 10)),
        pw.Text(
          'Status: ${r.status}',
          style: const pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _baris(String label, String nilai, {bool tebal = false}) {
  final style = pw.TextStyle(
    fontSize: 10,
    fontWeight: tebal ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [pw.Text(label, style: style), pw.Text(nilai, style: style)],
    ),
  );
}
