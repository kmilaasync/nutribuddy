import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/openfoodfacts_api.dart';

// Tes pemetaan OFF v3 -> map ProductResultPage, tanpa jaringan.
// Nilai gizi di fixture diambil dari hasil cek live OFF
// (15 Nov 2026); ingredients_text adalah contoh isi field.
void main() {
  group('toProductMap', () {
    test('Teh Botol Sosro original 8996006858016', () {
      final mapped = OpenFoodFactsApi.toProductMap(
        {
          'product_name': 'Tehbotol sosro original',
          'brands': 'teh botol sosro',
          'quantity': '450 ml',
          'ingredients_text': 'air, gula, teh',
          'selected_images': {
            'front': {
              'display': {'en': 'https://images.openfoodfacts.org/x.jpg'},
            },
          },
          'nutriments': {
            'energy-kcal_100g': 80,
            'energy-kcal_unit': 'kcal',
            'sugars_100g': 18,
            'sugars_unit': 'g',
            'fat_100g': 0,
            'fat_unit': 'g',
          },
        },
        '8996006858016',
      );

      expect(mapped['code'], '8996006858016');
      expect(mapped['product_name'], 'Tehbotol sosro original');
      expect(mapped['brands'], 'teh botol sosro');
      expect(mapped['quantity'], '450 ml');
      expect(mapped['ingredients_text'], 'air, gula, teh');

      final nutriments = mapped['nutriments'] as Map;
      expect(nutriments['energy-kcal_100g'], 80);
      expect(nutriments['energy-kcal_unit'], 'kcal');
      expect(nutriments['sugars_100g'], 18);
      expect(nutriments['fat_100g'], 0);
      expect(
        (mapped['selected_images'] as Map)['front']['display']['en'],
        'https://images.openfoodfacts.org/x.jpg',
      );
    });

    test('Kopiko / Torabika Cappuccino 8996001414002', () {
      final mapped = OpenFoodFactsApi.toProductMap(
        {
          'product_name': 'Torabika Cappuccino',
          'brands': 'Kopiko',
          'quantity': '25 g',
          'ingredients_text': 'gula, krimer, kopi',
          'nutriments': {
            'energy-kcal_100g': 440,
            'sugars_100g': 60,
            'fat_100g': 10,
          },
        },
        '8996001414002',
      );

      final nutriments = mapped['nutriments'] as Map;
      expect(nutriments['energy-kcal_100g'], 440);
      expect(nutriments['sugars_100g'], 60);
      expect(nutriments['fat_100g'], 10);
      // Satuan default bila API tidak mengirim `{key}_unit`.
      expect(nutriments['sugars_unit'], 'g');
      expect(mapped['selected_images'], isNull);
    });

    test('kunci lawas `{key}` dipakai bila `{key}_100g` tidak ada', () {
      final mapped = OpenFoodFactsApi.toProductMap(
        {
          'product_name': 'Contoh',
          'nutriments': {'sugars': 5.5, 'sugars_unit': 'g'},
        },
        '0000000000000',
      );

      final nutriments = mapped['nutriments'] as Map;
      expect(nutriments['sugars_100g'], 5.5);
      expect(nutriments['sugars_unit'], 'g');
    });

    test('image_url dibungkus ke bentuk selected_images', () {
      final mapped = OpenFoodFactsApi.toProductMap(
        {
          'product_name': 'Contoh',
          'image_url': 'https://images.openfoodfacts.org/y.jpg',
          'nutriments': {},
        },
        '0000000000000',
      );

      expect(
        (mapped['selected_images'] as Map)['front']['display']['en'],
        'https://images.openfoodfacts.org/y.jpg',
      );
    });

    test('produk kosong -> nutriments kosong, ingredients kosong', () {
      final mapped = OpenFoodFactsApi.toProductMap(
        {'product_name': 'Contoh'},
        '0000000000000',
      );

      expect((mapped['nutriments'] as Map).isEmpty, isTrue);
      expect(mapped['ingredients_text'], '');
      expect(mapped['selected_images'], isNull);
    });
  });
}
