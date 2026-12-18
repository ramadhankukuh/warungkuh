/// Format rupiah: 31350 -> "Rp 31.350"
String rupiah(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '${negative ? '-' : ''}Rp $buf';
}

/// Angka ribuan tanpa mata uang: 10000 -> "10.000"
String formatAngka(int value) => rupiah(value).replaceFirst('Rp ', '');

String _two(int n) => n.toString().padLeft(2, '0');

const List<String> _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String formatDateTime(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

/// Waktu dari server -> waktu lokal perangkat.
/// SQLite `datetime('now')` menghasilkan UTC tanpa akhiran Z; tanpa ini Flutter
/// menganggapnya waktu lokal sehingga jam tampil mundur 7 jam di WIB.
DateTime? parseWaktuServer(Object? nilai) {
  final s = nilai?.toString().trim() ?? '';
  if (s.isEmpty) return null;
  final iso = s.contains('T') ? s : s.replaceFirst(' ', 'T');
  final berzona = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(iso);
  final utc = berzona ? iso : '${iso}Z';
  return DateTime.tryParse(utc)?.toLocal();
}

/// Format tanggal Indonesia: "17 Des 2026, 14:32"
String formatTanggal(DateTime d) =>
    '${d.day} ${_bulan[d.month - 1]} ${d.year}, ${_two(d.hour)}:${_two(d.minute)}';

/// Tanggal singkat: "17 Des 2026"
String formatTanggalSingkat(DateTime d) =>
    '${d.day} ${_bulan[d.month - 1]} ${d.year}';

/// Tanggal angka: "17/12/2026"
String formatTanggalSlash(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// Hari/bulan: "17/12"
String formatHariBulan(DateTime d) => '${_two(d.day)}/${_two(d.month)}';

String bulanSingkat(DateTime d) => _bulan[d.month - 1];

/// Angka rupiah ringkas untuk grafik: 1020000 -> "1,02 jt", 791000 -> "791 rb".
String formatRupiahRingkas(int value) {
  if (value >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(2).replaceAll('.', ',')} jt';
  }
  if (value >= 1000) {
    return '${(value / 1000).round()} rb';
  }
  return '$value';
}

/// Nomor nota: RL + tanggal/bulan/tahun (2 digit) + urutan, mis. RL1812261.
String invoiceNumber(DateTime d, int seq) =>
    'RL${d.day.toString().padLeft(2, '0')}'
    '${d.month.toString().padLeft(2, '0')}'
    '${(d.year % 100).toString().padLeft(2, '0')}$seq';

/// "Rp28.500" (tanpa spasi).
String rupiahTight(int value) => rupiah(value).replaceFirst('Rp ', 'Rp');
