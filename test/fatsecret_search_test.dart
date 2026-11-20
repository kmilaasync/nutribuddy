import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/fatsecret_api.dart';

// Bentuk respons live foods/search/v5 (dites 2026-11-20): hasil di
// `foods_search.results.food` (list, atau satu map bila satu hasil).
// Bentuk lama `foods.food` tetap didukung.
void main() {
  group('FatSecretApi.parseSearchResults', () {
    test('bentuk live: list hasil', () {
      final result = FatSecretApi.parseSearchResults({
        'foods_search': {
          'max_results': '5',
          'total_results': '33',
          'results': {
            'food': [
              {
                'food_id': '3471554',
                'food_name': 'Hazelnut Spread',
                'brand_name': 'Nutella',
              },
              {
                'food_id': '123',
                'food_name': 'Hazelnut',
                'brand_name': null,
              },
            ],
          },
        },
      });

      expect(result.length, 2);
      expect(result[0]['food_id'], '3471554');
      expect(result[0]['food_name'], 'Hazelnut Spread');
      expect(result[0]['brand_name'], 'Nutella');
      expect(result[1]['brand_name'], '');
    });

    test('satu hasil sebagai map (bukan list)', () {
      final result = FatSecretApi.parseSearchResults({
        'foods_search': {
          'results': {
            'food': {
              'food_id': '999',
              'food_name': 'Teh Botol',
              'brand_name': 'Sosro',
            },
          },
        },
      });

      expect(result.length, 1);
      expect(result[0]['food_id'], '999');
    });

    test('bentuk lama foods.food tetap jalan', () {
      final result = FatSecretApi.parseSearchResults({
        'foods': {
          'food': {
            'food_id': '555',
            'food_name': 'Kopi',
            'brand_name': 'Kopiko',
          },
        },
      });

      expect(result.length, 1);
      expect(result[0]['food_id'], '555');
    });

    test('tidak ada hasil -> list kosong', () {
      expect(
        FatSecretApi.parseSearchResults({
          'foods_search': {'total_results': '0'},
        }),
        isEmpty,
      );
      expect(FatSecretApi.parseSearchResults({}), isEmpty);
    });
  });
}
