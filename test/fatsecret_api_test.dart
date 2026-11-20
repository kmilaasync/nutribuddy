import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/fatsecret_api.dart';
import 'package:nutribuddy/services/foodbase_api.dart';

// Contoh respons asli FatSecret (dari dokumentasi Postman resmi):
// food.get v5 "Colby Cheese" dan food/barcode/find-by-id/v2
// "Cherry Coke Zero (Can)". Tes ini memverifikasi pemetaan ke format
// yang dimengerti ProductResultPage — tanpa kredensial dan tanpa jaringan.
void main() {
  group('FatSecretApi.toProductMap', () {
    test('memakai sajian 100 g bila ada (Colby Cheese)', () {
      final food = <String, dynamic>{
        'food_id': '33691',
        'food_name': 'Colby Cheese',
        'brand_name': null,
        'food_type': 'Generic',
        'servings': {
          'serving': [
            {
              'serving_id': '29142',
              'serving_description': '1 slice (1 oz)',
              'metric_serving_amount': '28.000',
              'metric_serving_unit': 'g',
              'number_of_units': '1.000',
              'measurement_description': 'slice (1 oz)',
              'is_default': '1',
              'calories': '110',
              'carbohydrate': '0.72',
              'protein': '6.65',
              'fat': '8.99',
              'saturated_fat': '5.661',
              'sugar': '0.15',
              'sodium': '169',
            },
            {
              'serving_id': '56422',
              'serving_description': '100 g',
              'metric_serving_amount': '100.000',
              'metric_serving_unit': 'g',
              'number_of_units': '100.000',
              'measurement_description': 'g',
              'calories': '394',
              'carbohydrate': '2.57',
              'protein': '23.76',
              'fat': '32.11',
              'saturated_fat': '20.218',
              'sugar': '0.52',
              'sodium': '604',
            },
          ],
        },
      };

      final product = FatSecretApi.toProductMap(food, '0033691000000');
      final nutriments = product['nutriments'] as Map;

      expect(product['product_name'], 'Colby Cheese');
      expect(nutriments['energy-kcal_100g'], 394.0);
      expect(nutriments['energy-kcal_unit'], 'kcal');
      expect(nutriments['carbohydrates_100g'], 2.57);
      expect(nutriments['proteins_100g'], 23.76);
      expect(nutriments['fat_100g'], 32.11);
      expect(nutriments['saturated-fat_100g'], 20.218);
      expect(nutriments['sugars_100g'], 0.52);
      // Natrium: 604 mg -> 0.604 g.
      expect(nutriments['sodium_100g'], closeTo(0.604, 0.0001));
      expect(nutriments['sodium_unit'], 'g');
    });

    test('memakai sajian 100 ml untuk minuman (Cherry Coke Zero)', () {
      final food = <String, dynamic>{
        'food_id': '54835',
        'food_name': 'Cherry Coke Zero (Can)',
        'brand_name': 'Coca-Cola',
        'food_type': 'Brand',
        'food_images': {
          'food_image': [
            {
              'image_url':
                  'https://example.com/images/cherry-coke-zero.jpg',
            },
          ],
        },
        'servings': {
          'serving': [
            {
              'serving_id': '93128',
              'serving_description': '1 can',
              'metric_serving_amount': '355.000',
              'metric_serving_unit': 'ml',
              'number_of_units': '1.000',
              'measurement_description': 'serving',
              'is_default': '1',
              'calories': '0',
              'carbohydrate': '0',
              'protein': '0',
              'fat': '0',
              'sodium': '40',
              'sugar': '0',
            },
            {
              'serving_id': '0',
              'serving_description': '100 ml',
              'metric_serving_amount': '100.0',
              'metric_serving_unit': 'ml',
              'number_of_units': '100.0',
              'measurement_description': 'ml',
              'calories': '0',
              'carbohydrate': '0',
              'protein': '0',
              'fat': '0',
              'sodium': '11',
              'sugar': '0',
            },
          ],
        },
      };

      final product = FatSecretApi.toProductMap(food, '9300675079655');
      final nutriments = product['nutriments'] as Map;

      expect(product['product_name'], 'Cherry Coke Zero (Can)');
      expect(product['brands'], 'Coca-Cola');
      // Sajian 100 ml dipilih, bukan 1 kaleng (355 ml).
      expect(nutriments['sodium_100g'], closeTo(0.011, 0.0001));
      expect(product['quantity'], '100 ml');
      final images =
          product['selected_images'] as Map<String, dynamic>;
      expect(
        images['front']['display']['en'],
        'https://example.com/images/cherry-coke-zero.jpg',
      );
    });

    test('mengonversi sajian gram ke 100 g bila tidak ada sajian 100 g',
        () {
      final food = <String, dynamic>{
        'food_id': '1',
        'food_name': 'Keju Slice',
        'brand_name': 'Contoh',
        'servings': {
          'serving': {
            'serving_id': '1',
            'serving_description': '1 slice (1 oz)',
            'metric_serving_amount': '28.000',
            'metric_serving_unit': 'g',
            'number_of_units': '1.000',
            'measurement_description': 'slice (1 oz)',
            'is_default': '1',
            'calories': '110',
            'carbohydrate': '0.72',
            'protein': '6.65',
            'fat': '8.99',
            'saturated_fat': '5.661',
            'sugar': '0.15',
            'sodium': '169',
          },
        },
      };

      final product = FatSecretApi.toProductMap(food, '0000000000001');
      final nutriments = product['nutriments'] as Map;

      // 110 kcal per 28 g -> ~392.86 per 100 g.
      expect(
        nutriments['energy-kcal_100g'],
        closeTo(392.857, 0.01),
      );
      expect(nutriments['sodium_100g'], closeTo(0.6036, 0.001));
    });

    test('tanpa sajian: nutriments kosong tapi nama tetap ada', () {
      final food = <String, dynamic>{
        'food_id': '2',
        'food_name': 'Makanan Misterius',
        'brand_name': 'Tidak Ada',
      };

      final product = FatSecretApi.toProductMap(food, '0000000000002');

      expect(product['product_name'], 'Makanan Misterius');
      expect((product['nutriments'] as Map).isEmpty, isTrue);
      // FatSecret tidak menyediakan komposisi bahan.
      expect(product['ingredients_text'], '');
    });
  });

  group('FoodBaseApi.parseProduct', () {
    test('record Nutella asli: nama + merek', () {
      final record = <String, dynamic>{
        'id': '2fc13a3b-1913-5ab6-d2c7-8c09b56f93bb',
        'barcode': '3017620422003',
        'source': 'openfoodfacts',
        'name_default': 'Nutella',
        'brand': 'Ferrero',
        'nutriscore': 'e',
      };

      final product = FoodBaseApi.parseProduct(record);

      expect(product, isNotNull);
      expect(product!['name'], 'Nutella');
      expect(product['brand'], 'Ferrero');
    });

    test('tanpa merek: brand null, nama tetap ada (Indomie)', () {
      final record = <String, dynamic>{
        'barcode': '0089686120714',
        'name_default': 'Indomie instant noodles fried noodles',
        'brand': null,
      };

      final product = FoodBaseApi.parseProduct(record);

      expect(product, isNotNull);
      expect(product!['name'], 'Indomie instant noodles fried noodles');
      expect(product['brand'], isNull);
    });

    test('tanpa nama: null', () {
      expect(
        FoodBaseApi.parseProduct(<String, dynamic>{'brand': 'X'}),
        isNull,
      );
      expect(
        FoodBaseApi.parseProduct(
          <String, dynamic>{'name_default': '   ', 'brand': 'X'},
        ),
        isNull,
      );
    });
  });

  group('FatSecretApi.firstFoodId', () {
    test('food berupa list: ambil yang pertama', () {
      final result = <String, dynamic>{
        'foods': {
          'food': [
            {'food_id': '33691', 'food_name': 'Colby Cheese'},
            {'food_id': '54835', 'food_name': 'Cherry Coke Zero (Can)'},
          ],
          'max_results': '5',
          'total_results': '2',
        },
      };

      expect(FatSecretApi.firstFoodId(result), '33691');
    });

    test('food berupa satu map: pakai itu', () {
      final result = <String, dynamic>{
        'foods': {
          'food': {'food_id': '123', 'food_name': 'Nutella'},
          'total_results': '1',
        },
      };

      expect(FatSecretApi.firstFoodId(result), '123');
    });

    test('bentuk live v5: foods_search.results.food (Nutella)', () {
      // Fixture dari respons live 2026-11-20, dipotong ke field
      // yang dipakai parser.
      final result = <String, dynamic>{
        'foods_search': {
          'max_results': '5',
          'total_results': '33',
          'page_number': '0',
          'results': {
            'food': [
              {
                'food_id': '3471554',
                'food_name': 'Hazelnut Spread',
                'brand_name': 'Nutella',
              },
              {
                'food_id': '66929165',
                'food_name': 'Biscuits',
                'brand_name': 'Nutella',
              },
            ],
          },
        },
      };

      expect(FatSecretApi.firstFoodId(result), '3471554');
    });

    test('bentuk live v5 satu hasil: food berupa satu map', () {
      final result = <String, dynamic>{
        'foods_search': {
          'total_results': '1',
          'results': {
            'food': {'food_id': '3471554', 'food_name': 'Hazelnut Spread'},
          },
        },
      };

      expect(FatSecretApi.firstFoodId(result), '3471554');
    });

    test('tidak ada hasil / error: null', () {
      expect(
        FatSecretApi.firstFoodId(<String, dynamic>{
          'foods': {'food': [], 'total_results': '0'},
        }),
        isNull,
      );
      expect(
        FatSecretApi.firstFoodId(<String, dynamic>{
          'error': {'code': 21, 'message': 'Invalid IP address detected'},
        }),
        isNull,
      );
      expect(FatSecretApi.firstFoodId(<String, dynamic>{}), isNull);
    });
  });
}
