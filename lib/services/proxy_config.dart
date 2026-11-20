/// Konfigurasi proxy NutriBuddy (server Railway).
///
/// SEMUA rahasia provider (FatSecret client id/secret, FoodBase key)
/// tinggal di environment server — aplikasi TIDAK PERNAH melihatnya.
/// Yang aplikasi kirim cuma:
/// - base URL proxy (bukan rahasia — ini alamat server publik),
/// - `X-Proxy-Key` (kunci gerbang: membedakan request aplikasi asli
///   dari orang luar yang nebeng kuota; nilainya diisi saat build
///   lewat `--dart-define=PROXY_API_KEY=...`, BUKAN di-commit).
///
/// Setelah repo + Railway pindah ke Kamila, yang berubah cuma
/// `defaultValue` di bawah (domain Railway dia) — satu baris.
class ProxyConfig {
  /// Domain proxy. Bisa di-override saat build:
  /// `--dart-define=PROXY_BASE_URL=https://xxx.up.railway.app`
  static const String baseUrl = String.fromEnvironment(
    'PROXY_BASE_URL',
    defaultValue: 'https://nutribuddy-proxy-production.up.railway.app',
  );

  /// Kunci gerbang proxy. Diisi saat build release:
  /// `--dart-define=PROXY_API_KEY=...`
  /// Kosong = request tanpa header (hanya jalan bila servernya
  /// memang tidak memasang kunci, mis. proxy lokal buat dev).
  static const String apiKey = String.fromEnvironment('PROXY_API_KEY');

  /// Header untuk setiap request ke proxy.
  static Map<String, String> get headers {
    if (apiKey.isEmpty) return const {};
    return {'X-Proxy-Key': apiKey};
  }
}
