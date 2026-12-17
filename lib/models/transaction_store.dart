import 'package:flutter/foundation.dart';

import '../utils/format.dart';
import 'receipt.dart';

/// Riwayat transaksi selama aplikasi berjalan.
class TransactionStore extends ChangeNotifier {
  TransactionStore._();
  static final TransactionStore instance = TransactionStore._();

  final List<ReceiptData> _items = [];
  int _nextSeq = 42;

  /// Terbaru di atas.
  List<ReceiptData> get items => _items.reversed.toList(growable: false);
  bool get isEmpty => _items.isEmpty;

  String nextInvoice(DateTime time) {
    final invoice = invoiceNumber(time, _nextSeq);
    _nextSeq += 1;
    return invoice;
  }

  void add(ReceiptData r) {
    _items.add(r);
    notifyListeners();
  }
}
