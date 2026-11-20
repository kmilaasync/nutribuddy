import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/nutrition_grade.dart';

void main() {
  group('NutritionGrade.assess', () {
    test('Nutella (tinggi gula + lemak jenuh) -> E', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 539.0,
        'sugars_100g': 56.3,
        'saturated-fat_100g': 10.6,
        'sodium_100g': 0.011,
        'proteins_100g': 6.3,
        'fiber_100g': 0.0,
      });

      expect(result.grade, 'E');
      expect(result.score, isNotNull);
      expect(result.score!, greaterThanOrEqualTo(19));
    });

    test('Teh Botol (gula sedang) -> C', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 80.0,
        'sugars_100g': 18.0,
        'saturated-fat_100g': 0.0,
        'sodium_100g': 0.01,
        'proteins_100g': 0.0,
      });

      expect(result.grade, 'C');
      expect(result.score, 3);
    });

    test('Apel (rendah gula, ada serat) -> B', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 52.0,
        'sugars_100g': 10.0,
        'saturated-fat_100g': 0.0,
        'sodium_100g': 0.001,
        'proteins_100g': 0.3,
        'fiber_100g': 2.4,
      });

      expect(result.grade, 'B');
      expect(result.score, 0);
    });

    test('data kurang (cuma kalori) -> grade null', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 100.0,
      });

      expect(result.grade, isNull);
      expect(result.score, isNull);
      expect(result.explanation, contains('belum cukup'));
    });

    test('map kosong -> grade null', () {
      final result = NutritionGrade.assess({});

      expect(result.grade, isNull);
      expect(result.lights, isEmpty);
    });

    test('traffic light: lemak 20 g merah, gula 4 g hijau', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 400.0,
        'fat_100g': 20.0,
        'sugars_100g': 4.0,
        'saturated-fat_100g': 3.0,
        'sodium_100g': 0.08,
      });

      final byLabel = {
        for (final light in result.lights) light.label: light.level,
      };

      expect(byLabel['Lemak'], TrafficLevel.red);
      expect(byLabel['Gula'], TrafficLevel.green);
      expect(byLabel['Lemak jenuh'], TrafficLevel.amber);
    });

    test('garam dihitung dari natrium (0,4 g natrium = 1,0 g garam)', () {
      final result = NutritionGrade.assess({
        'energy-kcal_100g': 100.0,
        'sugars_100g': 1.0,
        'sodium_100g': 0.4,
      });

      final salt = result.lights.firstWhere(
        (light) => light.label == 'Garam',
      );

      expect(salt.value, closeTo(1.0, 0.001));
      expect(salt.level, TrafficLevel.amber);
    });

    test('label level: Rendah / Sedang / Tinggi', () {
      expect(TrafficLevel.green.label, 'Rendah');
      expect(TrafficLevel.amber.label, 'Sedang');
      expect(TrafficLevel.red.label, 'Tinggi');
    });
  });
}
