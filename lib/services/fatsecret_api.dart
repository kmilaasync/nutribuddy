import 'dart:convert';
import 'package:http/http.dart' as http;

/// Sumber data gizi NutriBuddy: **FatSecret Platform API**.
///
/// Menggantikan Open Food Facts sepenuhnya. Alur per scan:
/// 1. Minta access token OAuth 2.0 (client credentials) ke
///    `oauth.fatsecret.com/connect/token`, di-cache sampai hampir kedaluwarsa.
/// 2. Cari produk lewat barcode (GTIN-13) ke
///    `platform.fatsecret.com/rest/food/barcode/find-by-id/v2` —
///    endpoint ini **PREMIER-exclusive** (butuh scope `barcode`).
///    Akun Basic (gratis) TIDAK bisa memakainya.
/// 3. Petakan hasil FatSecret ke bentuk map yang sama seperti sebelumnya,
///    supaya `ProductResultPage` tidak perlu diubah: nama, merek, jumlah,
///    foto, dan `nutriments` per 100 g.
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
///   --dart-define=FATSECRET_CLIENT_SECRET=yyy`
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
  /// barcode tidak ditemukan di FatSecret.
  static Future<Map<String, dynamic>?> getProductByBarcode(
    String barcode,
  ) async {
    final token = await _fetchAccessToken();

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

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'FatSecret menolak permintaan. '
        'Kode: ${response.statusCode}. ${_errorText(response.body)}',
      );
    }

    final Map<String, dynamic> result =
        jsonDecode(utf8.decode(response.bodyBytes));

    final food = result['food'];

    if (food == null || food is! Map<String, dynamic>) {
      return null;
    }

    return toProductMap(food, barcode);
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
