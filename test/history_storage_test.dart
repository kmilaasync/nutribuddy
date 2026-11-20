import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/history_storage.dart';

void main() {
  group('HistoryStorage codec', () {
    HistoryEntry entry(String barcode, String name, double kcal) {
      return HistoryEntry(
        barcode: barcode,
        product: {
          'product_name': name,
          'brands': 'Merek Tes',
          'nutriments': {'energy-kcal_100g': kcal},
        },
        scannedAt: DateTime.utc(2026, 11, 20, 15, 0),
        source: 'barcode',
      );
    }

    test('encode/decode round trip', () {
      final entries = [
        entry('3017620422003', 'Hazelnut Spread', 539),
        entry('8996006858016', 'Teh Botol', 80),
      ];

      final decoded = HistoryStorage.decode(
        HistoryStorage.encode(entries),
      );

      expect(decoded.length, 2);
      expect(decoded[0].barcode, '3017620422003');
      expect(decoded[0].name, 'Hazelnut Spread');
      expect(decoded[0].brand, 'Merek Tes');
      expect(decoded[0].caloriesPer100g, 539.0);
      expect(decoded[0].source, 'barcode');
      expect(
        decoded[0].scannedAt,
        DateTime.utc(2026, 11, 20, 15, 0),
      );
      expect(decoded[1].name, 'Teh Botol');
    });

    test('decode string kosong/rusak -> []', () {
      expect(HistoryStorage.decode(''), isEmpty);
      expect(HistoryStorage.decode('bukan json'), isEmpty);
      expect(HistoryStorage.decode('{"bukan":"list"}'), isEmpty);
    });

    test('caloriesPer100g null bila tidak ada nutriments', () {
      final noNutrition = HistoryEntry(
        barcode: 'OCR',
        product: {'product_name': 'Produk dari label gizi'},
        scannedAt: DateTime.now(),
        source: 'ocr',
      );

      expect(noNutrition.caloriesPer100g, isNull);
      expect(noNutrition.name, 'Produk dari label gizi');
    });

    test('maxEntries = 50', () {
      expect(HistoryStorage.maxEntries, 50);
    });
  });
}
