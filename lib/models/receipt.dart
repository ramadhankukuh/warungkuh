import '../config.dart';
import '../utils/format.dart';

class ReceiptLine {
  final String name;
  final int qty;
  final int price;
  const ReceiptLine({
    required this.name,
    required this.qty,
    required this.price,
  });

  int get total => qty * price;
}

/// Progres simulasi pengiriman ekspedisi dari server.
class ProgresKirim {
  const ProgresKirim({
    required this.tahap,
    required this.totalTahap,
    required this.label,
    required this.detail,
    required this.selesai,
  });

  factory ProgresKirim.fromJson(Map<String, dynamic> j) => ProgresKirim(
        tahap: (j['tahap'] as num?)?.toInt() ?? 1,
        totalTahap: (j['totalTahap'] as num?)?.toInt() ?? 4,
        label: (j['label'] ?? '') as String,
        detail: (j['detail'] ?? '') as String,
        selesai: (j['selesai'] ?? false) as bool,
      );

  /// Tahap tercapai (1 = diserahkan, 2 = perjalanan, 3 = tiba, 4 = diterima).
  final int tahap;
  final int totalTahap;
  final String label;
  final String detail;
  final bool selesai;
}

/// Data nota pesanan konsumen (tanpa PB1).
class ReceiptData {
  final String invoice;
  final DateTime time;
  final String customer;
  final List<ReceiptLine> lines;
  final int subtotal;
  final int shippingCost;
  final int total;

  /// Paket pengiriman: Reguler, Ekspres, Ambil di warung.
  final String shippingPackage;
  final String shippingEta;
  final String destination;
  final String address;

  /// Metode: Transfer BCA, QRIS, Bayar di tempat.
  final String method;

  /// Status: Menunggu verifikasi, Diproses, Selesai.
  final String status;

  /// Lokasi/nama file bukti pembayaran (simulasi lokal; penyimpanan menyusul).
  final String proof;

  /// ID pesanan di backend (null bila dibuat di mode lokal).
  final int? orderId;

  /// Nomor resi kurir (diisi admin saat pesanan diproses).
  final String resi;

  /// Tahap simulasi pengiriman (hanya ekspedisi yang sudah diserahkan).
  final ProgresKirim? pengiriman;

  const ReceiptData({
    required this.invoice,
    required this.time,
    required this.customer,
    required this.lines,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.shippingPackage,
    required this.shippingEta,
    required this.destination,
    required this.address,
    required this.method,
    required this.status,
    this.proof = '',
    this.orderId,
    this.resi = '',
    this.pengiriman,
  });

  bool get isCompleted => status == 'Selesai';
  bool get isWaiting => status == 'Menunggu verifikasi';
  bool get isUnpaid => status == 'Menunggu pembayaran';
  bool get isCancelled => status == 'Dibatalkan';

  /// Teks nota polos untuk dibagikan.
  String toPlainText() {
    final b = StringBuffer();
    b.writeln(kStoreName);
    b.writeln(kStoreAddress);
    b.writeln('No: $invoice');
    b.writeln(formatTanggal(time));
    b.writeln('Pelanggan: $customer');
    b.writeln('--------------------------');
    for (final l in lines) {
      b.writeln(l.name);
      b.writeln('  ${l.qty}x @ ${rupiah(l.price)} = ${rupiah(l.total)}');
    }
    b.writeln('--------------------------');
    b.writeln('Subtotal : ${rupiah(subtotal)}');
    b.writeln('Ongkir   : ${shippingCost == 0 ? 'Gratis' : rupiah(shippingCost)}');
    b.writeln('TOTAL    : ${rupiah(total)}');
    b.writeln('Paket    : $shippingPackage ($shippingEta)');
    b.writeln('Tujuan   : $destination');
    b.writeln('Alamat   : $address');
    b.writeln('Metode   : $method');
    b.writeln('Status   : $status');
    return b.toString();
  }
}
