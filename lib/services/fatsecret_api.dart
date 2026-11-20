import 'dart:convert';
import 'package:http/http.dart' as http;

import 'foodbase_api.dart';
import 'openfoodfacts_api.dart';
import 'proxy_config.dart';

/// Sumber data gizi NutriBuddy: **FatSecret Platform API** (utama),
/// dengan **Open Food Facts** sebagai fallback terakhir — semuanya
/// lewat **proxy server NutriBuddy** (lihat [ProxyConfig]).
///
/// Alur per scan:
/// 1. Coba cari produk lewat barcode (GTIN-13) ke proxy
///    `/fatsecret/food/barcode/find-by-id/v2` — proxy yang meminta
///    token scope `barcode` ke FatSecret. Akun Premier langsung
///    berhasil di sini.
/// 2. `FoodBaseApi` mengubah barcode jadi nama + merek produk
///    (lewat proxy juga).
/// 3. Nama itu dicari di FatSecret lewat proxy
///    `/fatsecret/foods/search/v5` — diambil hasil pertama.
/// 4. Detail gizi hasil itu diambil lewat proxy `/fatsecret/food/v5`,
///    lalu dipetakan ke bentuk map yang sama seperti sebelumnya,
///    supaya `ProductResultPage` tidak perlu diubah: nama, merek,
///    jumlah, foto, dan `nutriments` per 100 g.
/// 5. Bila FatSecret tetap tidak menemukan produk, coba
///    `OpenFoodFactsApi` langsung by barcode (lewat proxy).
///    OFF adalah fallback TERAKHIR karena datanya disumbang pengguna
///    (kualitas tidak seragam), tapi cakupannya produk lokal Indonesia
///    (kode 899...) yang FatSecret belum tentu punya — mis. Teh Botol
///    Sosro original dan Kopiko / Torabika Cappuccino.
///
/// CATATAN:
/// - Dulu file ini meminta token OAuth 2.0 langsung dari aplikasi
///   (client id/secret di `--dart-define`). Itu sudah DIHAPUS:
///   token diminta server proxy, aplikasi tidak pernah memegang
///   kredensial provider apa pun. Satu-satunya yang dikirim aplikasi
///   adalah `X-Proxy-Key` (lihat [ProxyConfig]).
/// - FatSecret mengembalikan gizi **per sajian** (`servings`), bukan per
///   100 g. Kode ini memakai sajian "100 g" bila ada, kalau tidak
///   mengonversi dari sajian bermetrik gram (`metric_serving_unit: g`).
///   Kalau produk hanya punya sajian non-gram (mis. "1 kaleng"), nilai
///   yang dipakai adalah nilai per sajian itu.
/// - FatSecret TIDAK menyediakan komposisi bahan / alergen, jadi
///   `ingredients_text` selalu kosong dan Data Quality Indicator
///   maksimal 4/5.
/// - Natrium FatSecret dalam **mg**, dikonversi ke gram di sini.
/// - Bila proxy tidak bisa dijangkau / upstream gagal, method di sini
///   mengembalikan `null` (bukan melempar) supaya pemanggil bisa
///   menampilkan "produk tidak ditemukan" — kecuali [searchProducts]
///   dan [getProductByFoodId] yang melempar supaya UI pencarian
///   manual bisa membedakan gagal jaringan vs tidak ada hasil.
class FatSecretApi {
  /// GET JSON dari proxy. Melempar bila status bukan 200 atau body
  /// bukan JSON object.
  static Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final response = await http
        .get(uri, headers: ProxyConfig.headers)
        .timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception(
        'Proxy menolak permintaan. '
        'Kode: ${response.statusCode}. ${_errorText(response.body)}',
      );
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes));

    if (data is! Map<String, dynamic>) {
      throw Exception('Proxy mengembalikan respons yang tidak dikenal.');
    }

    return data;
  }

  /// Cari produk berdasarkan barcode. Mengembalikan map produk dalam
  /// format yang dimengerti `ProductResultPage`, atau `null` bila
  /// barcode tidak ditemukan di semua sumber (atau proxy/upstream
  /// gagal).
  ///
  /// Urutan: (1) endpoint barcode FatSecret — langsung berhasil bila
  /// akun Premier; (2) rantai fallback FoodBase -> `foods/search/v5`
  /// -> `food/v5`; (3) Open Food Facts langsung by barcode.
  static Future<Map<String, dynamic>?> getProductByBarcode(
    String barcode,
  ) async {
    // 1. Jalur langsung (Premier): barcode -> food. Gagal (scope,
    // whitelist, produk tidak ada, proxy down) -> lanjut fallback,
    // jangan gagalkan seluruh lookup.
    try {
      final direct = await _getByBarcodeEndpoint(barcode);
      if (direct != null) return direct;
    } catch (_) {
      // Lanjut ke rantai fallback.
    }

    // 2. Rantai fallback: barcode -> nama (FoodBase) ->
    // search FatSecret -> detail food.
    try {
      final resolved = await FoodBaseApi.resolveProduct(
        _toGtin13(barcode),
      );

      if (resolved != null) {
        final name = resolved['name']!;
        final brand = resolved['brand'];
        final query =
            (brand == null || brand.isEmpty) ? name : '$brand $name';

        final foodId = await _searchFoodId(query);

        if (foodId != null) {
          final food = await _getFoodById(foodId);

          if (food != null) {
            return toProductMap(food, barcode);
          }
        }
      }
    } catch (_) {
      // Lanjut ke fallback terakhir.
    }

    // 3. Fallback terakhir: Open Food Facts langsung by barcode —
    // cakupan produk lokal Indonesia (kode 899...) yang FatSecret
    // belum tentu punya.
    return OpenFoodFactsApi.getProductByBarcode(barcode);
  }

  /// Cari produk berdasarkan NAMA (untuk Input Manual).
  /// Mengembalikan daftar hasil (`food_id`, `food_name`,
  /// `brand_name`), bisa kosong bila tidak ada hasil. Melempar bila
  /// proxy gagal.
  static Future<List<Map<String, String>>> searchProducts(
    String query,
  ) async {
    final uri = Uri.parse(
      '${ProxyConfig.baseUrl}/fatsecret/foods/search/v5',
    ).replace(queryParameters: {
      'search_expression': query,
      'format': 'json',
      'max_results': '10',
    });

    final result = await _getJson(uri);

    return parseSearchResults(result);
  }

  /// Ambil satu produk lengkap dari `food_id` (hasil pencarian nama).
  /// `null` bila id tidak dikenal. Melempar bila proxy gagal.
  static Future<Map<String, dynamic>?> getProductByFoodId(
    String foodId,
  ) async {
    final uri = Uri.parse(
      '${ProxyConfig.baseUrl}/fatsecret/food/v5',
    ).replace(queryParameters: {
      'food_id': foodId,
      'format': 'json',
      'include_food_images': 'true',
    });

    final result = await _getJson(uri);
    final food = result['food'];

    if (food == null || food is! Map<String, dynamic>) {
      return null;
    }

    // Tidak ada barcode untuk hasil pencarian nama — kode produk
    // dikosongkan (halaman hasil menyembunyikan baris barcode).
    return toProductMap(food, '');
  }

  /// Jalur langsung: `food/barcode/find-by-id/v2` (lewat proxy).
  /// Mengembalikan map produk bila ketemu, `null` bila tidak ketemu
  /// ATAU bila endpoint mengembalikan error — supaya pemanggil bisa
  /// lanjut ke rantai fallback, bukan langsung gagal.
  static Future<Map<String, dynamic>?> _getByBarcodeEndpoint(
    String barcode,
  ) async {
    final uri = Uri.parse(
      '${ProxyConfig.baseUrl}/fatsecret/food/barcode/find-by-id/v2',
    ).replace(queryParameters: {
      'barcode': _toGtin13(barcode),
      'format': 'json',
      'region': 'ID',
      'language': 'id',
      'flag_default_serving': 'true',
      'include_food_images': 'true',
    });

    final response = await http
        .get(uri, headers: ProxyConfig.headers)
        .timeout(const Duration(seconds: 20));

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
  static Future<String?> _searchFoodId(String query) async {
    final results = await searchProducts(query);

    if (results.isEmpty) return null;

    return results.first['food_id'];
  }

  /// Ambil satu `food` lengkap dari `food/v5` berdasarkan [foodId].
  /// `null` bila respons tidak membawa food (mis. id tidak dikenal).
  static Future<Map<String, dynamic>?> _getFoodById(
    String foodId,
  ) async {
    final uri = Uri.parse(
      '${ProxyConfig.baseUrl}/fatsecret/food/v5',
    ).replace(queryParameters: {
      'food_id': foodId,
      'format': 'json',
      'include_food_images': 'true',
    });

    final result = await _getJson(uri);
    final food = result['food'];

    if (food == null || food is! Map<String, dynamic>) {
      return null;
    }

    return food;
  }

  /// Parse daftar hasil `foods/search/v5` menjadi
  /// `[{'food_id', 'food_name', 'brand_name'}]`.
  /// Dipisah sebagai method publik supaya bisa diuji tanpa jaringan.
  static List<Map<String, String>> parseSearchResults(
    Map<String, dynamic> result,
  ) {
    final foodsSearch = result['foods_search'];
    Object? food;

    if (foodsSearch is Map) {
      final results = foodsSearch['results'];
      if (results is Map) food = results['food'];
    }

    // Bentuk lama `foods.food` sebagai fallback.
    food ??= (result['foods'] is Map)
        ? (result['foods'] as Map)['food']
        : null;

    final items = <Map<String, dynamic>>[];

    if (food is Map<String, dynamic>) {
      items.add(food);
    } else if (food is List) {
      items.addAll(food.whereType<Map<String, dynamic>>());
    }

    return items
        .map(
          (item) => {
            'food_id': item['food_id']?.toString() ?? '',
            'food_name': item['food_name']?.toString() ?? '',
            'brand_name': item['brand_name']?.toString() ?? '',
          },
        )
        .where((item) => item['food_id']!.isNotEmpty)
        .toList();
  }

  /// Ambil `food_id` hasil pertama dari respons `foods/search/v5`.
  /// Dipisah sebagai method publik supaya bisa diuji tanpa kredensial
  /// dan tanpa jaringan. `food` bisa berupa satu map atau list.
  ///
  /// Bentuk live (dites 2026-11-20): `foods_search.results.food`
  /// (list, atau satu map bila cuma satu hasil). Bentuk lama
  /// `foods.food` tetap didukung sebagai fallback.
  static String? firstFoodId(Map<String, dynamic> result) {
    final results = parseSearchResults(result);

    if (results.isEmpty) return null;

    return results.first['food_id'];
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
