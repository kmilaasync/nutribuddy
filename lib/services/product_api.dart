
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProductApi {
  static Future<Map<String, dynamic>?> getProductByBarcode(
    String barcode,
  ) async {
    final uri = Uri.https(
      'world.openfoodfacts.org',
      '/api/v3/product/$barcode',
      {
        'fields':
            'code,product_name,generic_name,brands,quantity,'
            'selected_images,nutriments,nutrition,ingredients_text,'
            'allergens,completeness',
        'lc': 'id',
        'cc': 'id',
      },
    );

    final response = await http.get(
      uri,
      headers: {
        'User-Agent':
            'NutriBuddy/1.0 (kmilaa.edu@gmail.com)',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode == 404) {
      return null;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Gagal mengambil data produk. '
        'Kode: ${response.statusCode}',
      );
    }

    final Map<String, dynamic> result =
        jsonDecode(utf8.decode(response.bodyBytes));

    final product = result['product'];

    if (product == null || product is! Map<String, dynamic>) {
      return null;
    }

    return product;
  }
}
