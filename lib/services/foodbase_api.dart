import 'dart:convert';
import 'package:http/http.dart' as http;

/// Resolver barcode -> nama produk via **FoodBase Barcode Lookup API**.
///
/// Dipakai sebagai langkah pertama rantai fallback di
/// `FatSecretApi.getProductByBarcode`: endpoint barcode FatSecret itu
/// PREMIER-exclusive, jadi di akun Basic (gratis) barcode tidak bisa
/// dicari langsung. FoodBase mengubah barcode jadi nama + merek, lalu
/// nama itu dicari gizinya di FatSecret (`foods/search/v5`).
///
/// Yang dipakai dari FoodBase HANYA identitas (nama + merek) — angka
/// gizi tetap dari FatSecret, karena data gizi komunitas Open Food Facts
/// (sumber katalog FoodBase) dinilai kurang bisa diandalkan.
///
/// CATATAN:
/// - FoodBase mengembalikan 404 bila barcode tidak ada di katalog
///   (produk private-label / sangat baru / di luar Eropa-AS paling
///   sering miss) — di sini dipetakan ke `null`, bukan error.
/// - FoodBase duduk di belakang Cloudflare; User-Agent generik
///   (mis. bawaan klien HTTP) pernah ditolak 403, jadi dikirim
///   User-Agent eksplisit `NutriBuddy/1.0`.
/// - API key TIDAK BOLEH di-hardcode / di-commit. Isi saat build/run:
///   `flutter run --dart-define=FOODBASE_API_KEY=xxx`
class FoodBaseApi {
  static const String _baseUrl = 'https://foodbase.dev/v1';

  static const String _apiKey =
      String.fromEnvironment('FOODBASE_API_KEY');

  /// Cari nama + merek produk dari barcode. Mengembalikan
  /// `{'name': ..., 'brand': ...}` (brand bisa `null`), atau `null`
  /// bila barcode tidak ada di katalog FoodBase.
  static Future<Map<String, String?>?> resolveProduct(
    String barcode,
  ) async {
    if (_apiKey.isEmpty) {
      throw Exception(
        'API key FoodBase belum diatur. Jalankan aplikasi dengan '
        '--dart-define=FOODBASE_API_KEY=...',
      );
    }

    final uri = Uri.parse(
      '$_baseUrl/foods/barcode/${Uri.encodeComponent(barcode)}',
    );

    final response = await http.get(
      uri,
      headers: {
        'X-API-Key': _apiKey,
        // Lihat catatan di atas: tanpa UA eksplisit Cloudflare
        // pernah menolak permintaan dengan 403.
        'User-Agent': 'NutriBuddy/1.0',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'FoodBase menolak permintaan. '
        'Kode: ${response.statusCode}.',
      );
    }

    final Map<String, dynamic> data =
        jsonDecode(utf8.decode(response.bodyBytes));

    return parseProduct(data);
  }

  /// Petakan satu record FoodBase ke nama + merek.
  /// Dipisah sebagai method publik supaya bisa diuji tanpa key dan
  /// tanpa jaringan.
  static Map<String, String?>? parseProduct(
    Map<String, dynamic> data,
  ) {
    final name = data['name_default']?.toString().trim();

    if (name == null || name.isEmpty) {
      return null;
    }

    final brand = data['brand']?.toString().trim();

    return {
      'name': name,
      'brand': (brand == null || brand.isEmpty) ? null : brand,
    };
  }
}
