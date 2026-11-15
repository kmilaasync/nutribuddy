import 'dart:convert';
import 'package:http/http.dart' as http;

import 'foodbase_api.dart';
import 'openfoodfacts_api.dart';

/// Sumber data gizi NutriBuddy: **FatSecret Platform API** (utama),
/// dengan **Open Food Facts** sebagai fallback terakhir.
///
/// Alur per scan:
/// 1. Minta access token OAuth 2.0 (client credentials) ke
///    `oauth.fatsecret.com/connect/token`, di-cache sampai hampir kedaluwarsa.
/// 2. Coba cari produk lewat barcode (GTIN-13) ke
///    `platform.fatsecret.com/rest/food/barcode/find-by-id/v2` —
///    endpoint ini **PREMIER-exclusive** (butuh scope `barcode`).
///    Akun Basic (gratis) TIDAK bisa memakainya, jadi bila endpoint
///    ini mengembalikan error / tidak menemukan produk, lanjut ke
///    rantai fallback (langkah 3–5).
/// 3. `FoodBaseApi` mengubah barcode jadi nama + merek produk.
/// 4. Nama itu dicari di FatSecret lewat `foods/search/v5`
///    (scope `basic`, bisa dipakai akun gratis) — diambil hasil
///    pertama.
/// 5. Detail gizi hasil itu diambil lewat `food/v5`, lalu dipetakan
///    ke bentuk map yang sama seperti sebelumnya, supaya
///    `ProductResultPage` tidak perlu diubah: nama, merek, jumlah,
///    foto, dan `nutriments` per 100 g.
///    (Bila akun nanti naik ke Premier, langkah 2 langsung berhasil
///    dan rantai fallback tidak terpakai.)
/// 6. Bila FatSecret tetap tidak menemukan produk, coba
///    `OpenFoodFactsApi` langsung by barcode. OFF adalah fallback
///    TERAKHIR karena datanya disumbang pengguna (kualitas tidak
///    seragam), tapi cakupannya produk lokal Indonesia (kode 899...)
///    yang FatSecret belum tentu punya — mis. Teh Botol Sosro
///    original dan Kopiko / Torabika Cappuccino.
///
/// CATATAN:
/// - FatSecret mengembalikan gizi **per sajian** (`servings`), bukan per
///   100 g. Kode ini memakai sajian "100 g" bila ada, kalau tidak
///   mengonversi dari sajian bermetrik gram (`metric_serving_unit: g`).
///   Kalau produk hanya punya sajian non-gram (mis. "1 kaleng"), nilai
///   yang dipakai adalah nilai per sajian itu.
/// - FatSecret TIDAK menyediakan komposisi bahan / alergen, jadi
///   `ingredients_text` selalu kosong dan Data Quality Indicator
///   maksimal 4/5.
/// - Natrium FatSecret dalam **mg**, dikonversi ke gram di sini.
/// - Kredensial TIDAK BOLEH di-hardcode / di-commit. Isi saat build/run:
///   `flutter run --dart-define=FATSECRET_CLIENT_ID=xxx
///   --dart-define=FATSECRET_CLIENT_SECRET=yyy
///   --dart-define=FOODBASE_API_KEY=zzz`
class FatSecretApi {
  static const String _tokenUrl =
      'https://oauth.fatsecret.com/connect/token';
  static const String _apiBase = 'https://platform.fatsecret.com/rest';

  static const String _clientId =
      String.fromEnvironment('FATSECRET_CLIENT_ID');
  static const String _clientSecret =
      String.fromEnvironment('FATSECRET_CLIENT_SECRET');

  static String? _accessToken;
  static DateTime? _tokenExpiresAt;

  /// Cari produk berdasarkan barcode. Mengembalikan map produk dalam
  /// format yang dimengerti `ProductResultPage`, atau `null` bila
  /// barcode tidak ditemukan di semua sumber.
  ///
  /// Urutan: (1) endpoint barcode FatSecret — langsung berhasil bila
  /// akun Premier; (2) rantai fallback FoodBase -> `foods/search/v5`
  /// -> `food/v5`, yang jalan di akun Basic; (3) Open Food Facts
  /// langsung by barcode — jaring pengaman terakhir untuk produk
  /// lokal yang tidak ada di FatSecret.
  static Future<Map<String, dynamic>?> getProductByBarcode(
    String barcode,
  ) async {
    final token = await _fetchAccessToken();

    // 1. Jalur langsung (Premier): barcode -> food.
    final direct = await _getByBarcodeEndpoint(token, barcode);

    if (direct != null) {
      return direct;
    }

    // 2. Rantai fallback (Basic): barcode -> nama (FoodBase) ->
    // search FatSecret -> detail food.
    final resolved = await FoodBaseApi.resolveProduct(
      _toGtin13(barcode),
    );

    if (resolved != null) {
      final name = resolved['name']!;
      final brand = resolved['brand'];
      final query =
          (brand == null || brand.isEmpty) ? name : '$brand $name';

      final foodId = await _searchFoodId(token, query);

      if (foodId != null) {
        final food = await _getFoodById(token, foodId);

        if (food != null) {
          return toProductMap(food, barcode);
        }
      }
    }

    // 3. Fallback terakhir: Open Food Facts langsung by barcode —
    // cakupan produk lokal Indonesia (kode 899...) yang FatSecret
    // belum tentu punya. Dipanggil terakhir karena data OFF
    // disumbang pengguna (kualitas tidak seragam).
    return OpenFoodFactsApi.getProductByBarcode(barcode);
  }

  /// Jalur langsung: `food/barcode/find-by-id/v2`.
  /// Mengembalikan map produk bila ketemu, `null` bila tidak ketemu
  /// ATAU bila endpoint mengembalikan error (mis. akun Basic belum
  /// punya scope `barcode`, atau IP belum masuk whitelist) — supaya
  /// pemanggil bisa lanjut ke rantai fallback, bukan langsung gagal.
  static Future<Map<String, dynamic>?> _getByBarcodeEndpoint(
    String token,
    String barcode,
  ) async {
    final uri = Uri.parse(
      '$_apiBase/food/barcode/find-by-id/v2',
    ).replace(queryParameters: {
      'barcode': _toGtin13(barcode),
      'format': 'json',
      'region': 'ID',
      'language': 'id',
      'flag_default_serving': 'true',
      'include_food_images': 'true',
    });

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));

    // FatSecret mengembalikan error (termasuk IP whitelist dan scope)
    // sebagai HTTP 200 dengan body `{"error": {...}}` — bukan 404.
    // Semua itu di sini berarti "jalur ini tidak bisa", bukan
    // "produk tidak ada", jadi kembalikan null agar fallback jalan.
    if (response.statusCode != 200) {
      return null;
    }

    final Map<String, dynamic> result =
        jsonDecode(utf8.decode(response.bodyBytes));

    final food = result['food'];

    if (food == null || food is! Map<String, dynamic>) {
      return null;
    }

    return toProductMap(food, barcode);
  }

  /// Cari `food_id` hasil pertama dari `foods/search/v5` untuk [query]
  /// ("Merek Nama" atau nama saja). `null` bila tidak ada hasil.
  static Future<String?> _searchFoodId(
    String token,
    String query,
  ) async {
    final uri = Uri.parse(
      '$_apiBase/foods/search/v5',
    ).replace(queryParameters: {
      'search_expression': query,
      'format': 'json',
      'max_results': '5',
    });

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'FatSecret menolak pencarian. '
        'Kode: ${response.statusCode}. ${_errorText(response.body)}',
      );
    }

    final Map<String, dynamic> result =
        jsonDecode(utf8.decode(response.bodyBytes));

    return firstFoodId(result);
  }

  /// Ambil satu `food` lengkap dari `food/v5` berdasarkan [foodId].
  /// `null` bila respons tidak membawa food (mis. id tidak dikenal).
  static Future<Map<String, dynamic>?> _getFoodById(
    String token,
    String foodId,
  ) async {
    final uri = Uri.parse('$_apiBase/food/v5').replace(
      queryParameters: {
        'food_id': foodId,
        'format': 'json',
        'include_food_images': 'true',
      },
    );

    final response = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'FatSecret menolak permintaan detail. '
        'Kode: ${response.statusCode}. ${_errorText(response.body)}',
      );
    }

    final Map<String, dynamic> result =
        jsonDecode(utf8.decode(response.bodyBytes));

    final food = result['food'];

    if (food == null || food is! Map<String, dynamic>) {
      return null;
    }

    return food;
  }

  /// Ambil `food_id` hasil pertama dari respons `foods/search/v5`.
  /// Dipisah sebagai method publik supaya bisa diuji tanpa kredensial
  /// dan tanpa jaringan. `food` bisa berupa satu map atau list.
  static String? firstFoodId(Map<String, dynamic> result) {
    final foods = result['foods'];

    if (foods is! Map) {
      return null;
    }

    final food = foods['food'];

    if (food is Map<String, dynamic>) {
      return food['food_id']?.toString();
    }

    if (food is List && food.isNotEmpty) {
      final first = food.first;

      if (first is Map<String, dynamic>) {
        return first['food_id']?.toString();
      }
    }

    return null;
  }

  /// Barcode harus GTIN-13 (13 digit, diisi nol di depan bila kurang).
  /// EAN-8 dan UPC-A ikut aturan yang sama.
  static String _toGtin13(String barcode) {
    final digits = barcode.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.length < 13) {
      return digits.padLeft(13, '0');
    }

    return digits;
  }

  static String _errorText(String body) {
    try {
      final data = jsonDecode(body);

      if (data is Map) {
        final error = data['error'];

        if (error is Map && error['message'] != null) {
          return error['message'].toString();
        }
      }
    } catch (_) {
      // Bukan JSON — pakai body apa adanya (dipotong).
    }

    return body.length > 200 ? '${body.substring(0, 200)}…' : body;
  }

  /// Minta (atau pakai ulang) access token OAuth 2.0 client credentials.
  static Future<String> _fetchAccessToken() async {
    if (_accessToken != null &&
        _tokenExpiresAt != null &&
        DateTime.now().isBefore(
          _tokenExpiresAt!.subtract(const Duration(minutes: 5)),
        )) {
      return _accessToken!;
    }

    if (_clientId.isEmpty || _clientSecret.isEmpty) {
      throw Exception(
        'Kredensial FatSecret belum diatur. Jalankan aplikasi dengan '
        '--dart-define=FATSECRET_CLIENT_ID=... '
        '--dart-define=FATSECRET_CLIENT_SECRET=...',
      );
    }

    final basic = base64Encode(utf8.encode('$_clientId:$_clientSecret'));

    final response = await http.post(
      Uri.parse(_tokenUrl),
      headers: {
        'Authorization': 'Basic $basic',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: 'grant_type=client_credentials&scope=basic',
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Gagal login ke FatSecret. '
        'Kode: ${response.statusCode}. ${_errorText(response.body)}',
      );
    }

    final Map<String, dynamic> data = jsonDecode(response.body);

    final token = data['access_token']?.toString();

    if (token == null || token.isEmpty) {
      throw Exception('FatSecret tidak mengembalikan access token.');
    }

    _accessToken = token;

    final expiresIn =
        int.tryParse(data['expires_in']?.toString() ?? '') ?? 86400;

    _tokenExpiresAt = DateTime.now().add(Duration(seconds: expiresIn));

    return token;
  }

  /// Petakan satu food FatSecret ke map produk yang dimengerti
  /// `ProductResultPage` (bentuk yang sama seperti dari Open Food Facts
  /// sebelumnya: `product_name`, `brands`, `quantity`,
  /// `selected_images`, dan `nutriments` per 100 g).
  /// Dipisah sebagai method publik supaya bisa diuji tanpa kredensial.
  static Map<String, dynamic> toProductMap(
    Map<String, dynamic> food,
    String barcode,
  ) {
    final servings = _servings(food);
    final serving =
        _per100gServing(servings) ?? _defaultServing(servings);

    // Faktor pengali ke 100 g. Hanya berlaku bila sajiannya bermetrik
    // gram; untuk ml diasumsikan 1 ml ~= 1 g (umum untuk minuman).
    var factor = 1.0;

    if (serving != null) {
      final amount = _toDouble(serving['metric_serving_amount']);
      final unit =
          serving['metric_serving_unit']?.toString().toLowerCase();

      if (amount != null &&
          amount > 0 &&
          (unit == 'g' || unit == 'ml') &&
          (amount - 100).abs() > 0.01) {
        factor = 100 / amount;
      }
    }

    double? scaled(String key) {
      if (serving == null) return null;

      final value = _toDouble(serving[key]);

      if (value == null) return null;

      return value * factor;
    }

    // Natrium FatSecret dalam mg; halaman hasil menampilkannya dalam g.
    final sodiumMg = scaled('sodium');
    final sodiumG = sodiumMg == null ? null : sodiumMg / 1000;

    // Satuan hanya ditulis bila nilainya ada — supaya `nutriments` yang
    // kosong benar-benar kosong (halaman hasil menganggap itu "tidak ada").
    final nutriments = <String, dynamic>{};

    void addNutriment(String key, double? valuePer100g, String unit) {
      if (valuePer100g == null) return;
      nutriments['${key}_100g'] = valuePer100g;
      nutriments['${key}_unit'] = unit;
    }

    addNutriment('energy-kcal', scaled('calories'), 'kcal');
    addNutriment('carbohydrates', scaled('carbohydrate'), 'g');
    addNutriment('sugars', scaled('sugar'), 'g');
    addNutriment('fat', scaled('fat'), 'g');
    addNutriment('saturated-fat', scaled('saturated_fat'), 'g');
    addNutriment('proteins', scaled('protein'), 'g');
    addNutriment('sodium', sodiumG, 'g');

    return {
      'code': barcode,
      'product_name': food['food_name'],
      'generic_name': null,
      'brands': food['brand_name'],
      'quantity': serving?['serving_description'],
      'selected_images': _selectedImages(food),
      'nutriments': nutriments,
      // FatSecret tidak menyediakan komposisi bahan / alergen.
      'ingredients_text': '',
    };
  }

  static List<Map<String, dynamic>> _servings(
    Map<String, dynamic> food,
  ) {
    final servings = food['servings'];

    if (servings is! Map) return [];

    final serving = servings['serving'];

    if (serving is Map<String, dynamic>) return [serving];

    if (serving is List) {
      return serving.whereType<Map<String, dynamic>>().toList();
    }

    return [];
  }

  /// Sajian "100 g" (atau "100 ml") bila ada — nilainya langsung per 100.
  static Map<String, dynamic>? _per100gServing(
    List<Map<String, dynamic>> servings,
  ) {
    for (final serving in servings) {
      final amount = _toDouble(serving['metric_serving_amount']);
      final unit =
          serving['metric_serving_unit']?.toString().toLowerCase();
      final description =
          serving['serving_description']?.toString().toLowerCase() ?? '';

      if (amount != null &&
          (amount - 100).abs() < 0.01 &&
          (unit == 'g' || unit == 'ml')) {
        return serving;
      }

      if (description == '100 g' || description == '100 ml') {
        return serving;
      }
    }

    return null;
  }

  static Map<String, dynamic>? _defaultServing(
    List<Map<String, dynamic>> servings,
  ) {
    if (servings.isEmpty) return null;

    for (final serving in servings) {
      if (serving['is_default']?.toString() == '1') {
        return serving;
      }
    }

    return servings.first;
  }

  static Map<String, dynamic>? _selectedImages(
    Map<String, dynamic> food,
  ) {
    final images = food['food_images'];

    if (images is! Map) return null;

    final image = images['food_image'];

    final url = image is Map
        ? image['image_url']?.toString()
        : image is List && image.isNotEmpty && image.first is Map
            ? (image.first as Map)['image_url']?.toString()
            : null;

    if (url == null || !url.startsWith('http')) return null;

    // Bentuk yang sama seperti Open Food Facts, supaya
    // `ProductResultPage.imageUrl` tidak perlu diubah.
    return {
      'front': {
        'display': {'en': url},
      },
    };
  }

  static double? _toDouble(Object? value) {
    if (value == null) return null;

    if (value is num) return value.toDouble();

    return double.tryParse(value.toString());
  }
}
