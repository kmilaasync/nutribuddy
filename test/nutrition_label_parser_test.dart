import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/nutrition_label_parser.dart';

void main() {
  group('NutritionLabelParser.parse', () {
    test('label Indonesia (Nutella): semua zat terbaca', () {
      const text = '''
INFORMASI NILAI GIZI
Energi Total 539 kkal
Lemak Total 31 g
Lemak Jenuh 10,6 g
Protein 6,3 g
Karbohidrat Total 57,5 g
Gula 56,3 g
Natrium 11 mg
''';

      final result = NutritionLabelParser.parse(text);

      expect(result['energy-kcal_100g'], 539.0);
      expect(result['fat_100g'], 31.0);
      expect(result['saturated-fat_100g'], closeTo(10.6, 0.001));
      expect(result['proteins_100g'], closeTo(6.3, 0.001));
      expect(result['carbohydrates_100g'], closeTo(57.5, 0.001));
      expect(result['sugars_100g'], closeTo(56.3, 0.001));
      // Natrium 11 mg -> 0,011 g.
      expect(result['sodium_100g'], closeTo(0.011, 0.0001));
    });

    test('energi kJ dikonversi ke kkal', () {
      const text = '''
Energy 2255 kJ
Protein 6.3 g
''';

      final result = NutritionLabelParser.parse(text);

      expect(result['energy-kcal_100g'], closeTo(539.0, 1.0));
      expect(result['proteins_100g'], closeTo(6.3, 0.001));
    });

    test('garam dikonversi ke natrium (1,5 g garam = 0,6 g natrium)', () {
      const text = '''
Garam 1,5 g
Gula 2 g
''';

      final result = NutritionLabelParser.parse(text);

      expect(result['sodium_100g'], closeTo(0.6, 0.001));
      expect(result['sugars_100g'], 2.0);
    });

    test('lemak jenuh tidak salah masuk ke lemak total', () {
      const text = '''
Lemak Total 31 g
Lemak Jenuh 10 g
''';

      final result = NutritionLabelParser.parse(text);

      expect(result['fat_100g'], 31.0);
      expect(result['saturated-fat_100g'], 10.0);
    });

    test('teks tanpa gizi -> map kosong', () {
      final result = NutritionLabelParser.parse(
        'PROMO BELI 1 GRATIS 1\nBERLAKU SAMPAI 31 DESEMBER',
      );

      expect(result, isEmpty);
      expect(NutritionLabelParser.foundCount('PROMO BELI 1'), 0);
    });

    test('foundCount menghitung zat yang terbaca', () {
      expect(
        NutritionLabelParser.foundCount(
          'Energi 100 kkal\nGula 5 g\nTidak penting 123',
        ),
        2,
      );
    });
  });
}
