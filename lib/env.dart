/// Konfigurasi build via --dart-define. Kosong = mode offline (aset lokal).
/// Contoh: flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8787
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
