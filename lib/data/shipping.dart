/// Tabel tarif pengiriman lokal RasaLoka (cadangan tanpa RajaOngkir).
///
/// Rumus: tarif dasar paket + faktor jarak tujuan.
/// - Reguler Rp 5.000, Ekspres Rp 9.000, Ambil di warung Rp 0.
/// - Faktor jarak diambil dari tabel [kShippingDestinations] di bawah.
class ShippingPackage {
  const ShippingPackage({
    required this.id,
    required this.label,
    required this.eta,
    required this.baseRate,
  });

  final String id;
  final String label;
  final String eta;
  final int baseRate;

  bool get isPickup => id == 'ambil';

  /// Ongkir untuk paket ini menuju [destination].
  int costTo(ShippingDestination destination) {
    if (isPickup) return 0;
    return baseRate + destination.faktorJarak;
  }
}

class ShippingDestination {
  const ShippingDestination({
    required this.label,
    required this.jarakKm,
    required this.faktorJarak,
  });

  final String label;
  final double jarakKm;

  /// Tambahan biaya berdasarkan jarak dari toko (perkiraan tarif lokal).
  final int faktorJarak;

  String get jarakLabel => '${jarakKm.toStringAsFixed(1).replaceAll('.', ',')} km';
}

const List<ShippingPackage> kShippingPackages = [
  ShippingPackage(
    id: 'reguler',
    label: 'Reguler',
    eta: 'Tiba 2–3 jam',
    baseRate: 5000,
  ),
  ShippingPackage(
    id: 'ekspres',
    label: 'Ekspres',
    eta: 'Tiba 30–45 menit',
    baseRate: 9000,
  ),
  ShippingPackage(
    id: 'ambil',
    label: 'Ambil di warung',
    eta: 'Siap dalam 10 menit',
    baseRate: 0,
  ),
];

/// Titik awal pengiriman lokal: kampus UDINUS, Pendrikan Kidul, Semarang Tengah.
const List<ShippingDestination> kShippingDestinations = [
  ShippingDestination(
    label: 'Semarang Tengah',
    jarakKm: 1.2,
    faktorJarak: 0,
  ),
  ShippingDestination(
    label: 'Semarang Timur',
    jarakKm: 4.0,
    faktorJarak: 0,
  ),
  ShippingDestination(
    label: 'Tembalang, Semarang',
    jarakKm: 6.0,
    faktorJarak: 2000,
  ),
  ShippingDestination(
    label: 'Pedurungan, Semarang',
    jarakKm: 7.0,
    faktorJarak: 3500,
  ),
  ShippingDestination(
    label: 'Ngaliyan, Semarang',
    jarakKm: 12.5,
    faktorJarak: 4000,
  ),
  ShippingDestination(
    label: 'Mranggen, Demak',
    jarakKm: 15.5,
    faktorJarak: 6000,
  ),
];
