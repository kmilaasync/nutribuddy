import 'dart:convert';
import 'package:http/http.dart' as http;

import 'proxy_config.dart';

/// Fallback TERAKHIR rantai scan: Open Food Facts API v3, dipanggil
/// lewat **proxy server NutriBuddy** (lihat [ProxyConfig]) — OFF
/// sendiri publik tanpa kunci, tapi tetap lewat proxy supaya aplikasi
/// cuma bicara ke satu server.
///
/// Dipakai hanya bila FatSecret tidak menemukan produk — baik lewat
/// endpoint barcode (Premier) maupun rantai FoodBase -> search.
/// Alasan: OFF punya cakupan produk lokal Indonesia (kode 899...)
/// yang FatSecret belum tentu punya. Contoh yang sudah dicek live:
/// Teh Botol Sosro original (`8996006858016`, 80 kcal, gula 18 g)
/// dan Kopiko / Torabika Cappuccino (`8996001414002`, 440 kcal,
/// gula 60 g) — keduanya ada di OFF lengkap dengan gizinya.
///
/// Data OFF disumbang pengguna, jadi kualitasnya tidak seragam
/// (ada entri kosong / angka aneh). Karena itu OFF SELALU terakhir:
/// hasil FatSecret yang lebih rapi tetap diutamakan. `ingredients_text`
/// OFF ikut dipetakan (FatSecret tidak menyediakannya), jadi Data
/// Quality Indicator hasil OFF bisa lebih tinggi dari hasil FatSecret.
class OpenFoodFactsApi {
  /// Cari produk berdasarkan barcode (GTIN-13 / EAN-13).
  /// `null` bila tidak ditemukan, respons bukan 200, atau jaringan
  /// bermasalah (OFF kadang 503) — pemanggil sudah tidak punya
  /// fallback lain, jadi `null` berarti "produk tidak ketemu".
  static Future<Map<String, dynamic>?> getProductByBarcode(
    String barcode,
  ) async {
    final uri = Uri.parse(
      '${ProxyConfig.baseUrl}/off/product/$barcode',
    );

    try {
      final response = await http
          .get(uri, headers: ProxyConfig.headers)
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        return null;
      }

      final Map<String, dynamic> result =
          jsonDecode(utf8.decode(response.bodyBytes));

      // OFF v3: status "success" bila ketemu ("failure" bila tidak).
      // (v2 dulu memakai status 1/0 — terima keduanya untuk jaga-jaga.)
      // Bila `status` tidak ada (mis. lewat proxy), cukup periksa
      // ada tidaknya map `product`.
      if (result['status'] != null &&
          result['status'] != 'success' &&
          result['status'] != 1) {
        return null;
      }

      final product = result['product'];

      if (product is! Map<String, dynamic>) {
        return null;
      }

      return toProductMap(product, barcode);
    } catch (_) {
      // Timeout / 503 / jaringan bermasalah. Bukan akhir dunia —
      // pemanggil tinggal menampilkan "produk tidak ditemukan".
      return null;
    }
  }

  /// Petakan satu produk OFF ke map yang dimengerti
  /// `ProductResultPage` (bentuk yang sama seperti dari FatSecret:
  /// `product_name`, `brands`, `quantity`, `selected_images`, dan
  /// `nutriments` per 100 g).
  /// Dipisah sebagai method publik supaya bisa diuji tanpa jaringan.
  static Map<String, dynamic> toProductMap(
    Map<String, dynamic> product,
    String barcode,
  ) {
    return {
      'code': barcode,
      'product_name': product['product_name'],
      'generic_name': product['generic_name'],
      'brands': product['brands'],
      'quantity': product['quantity'],
      'selected_images': _selectedImages(product),
      'nutriments': _nutriments(product['nutriments']),
      'ingredients_text': product['ingredients_text'] ?? '',
    };
  }

  /// Ambil nutrisi per 100 g. OFF v3 biasanya mengembalikan
  /// `{key}_100g` (mis. `sugars_100g: 18`) sekaligus `{key}` lawas
  /// yang nilainya sama dengan per 100 g — pakai `_100g` dulu,
  /// jatuh ke `{key}` bila tidak ada.
  static Map<String, dynamic> _nutriments(Object? raw) {
    final nutriments = <String, dynamic>{};

    if (raw is! Map) {
      return nutriments;
    }

    void add(String key, String unit) {
      final value = _toDouble(raw['${key}_100g']) ?? _toDouble(raw[key]);

      if (value == null) return;

      nutriments['${key}_100g'] = value;
      nutriments['${key}_unit'] =
          raw['${key}_unit']?.toString() ?? unit;
    }

    add('energy-kcal', 'kcal');
    add('carbohydrates', 'g');
    add('sugars', 'g');
    add('fat', 'g');
    add('saturated-fat', 'g');
    add('proteins', 'g');
    add('sodium', 'g');
    add('fiber', 'g');
    add('salt', 'g');

    return nutriments;
  }

  /// Foto: pakai `selected_images` OFF apa adanya (bentuknya sama
  /// seperti yang dibaca `ProductResultPage`); bila tidak ada,
  /// bungkus `image_url` ke bentuk yang sama.
  static Map<String, dynamic>? _selectedImages(
    Map<String, dynamic> product,
  ) {
    final selected = product['selected_images'];

    if (selected is Map<String, dynamic> && selected.isNotEmpty) {
      return selected;
    }

    final url = product['image_url']?.toString();

    if (url == null || !url.startsWith('http')) {
      return null;
    }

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
