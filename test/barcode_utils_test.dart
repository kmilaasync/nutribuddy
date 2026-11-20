import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/services/barcode_utils.dart';

// Barcode asli dari README NutriBuddy (sudah dites live) + kasus QR.
void main() {
  group('BarcodeUtils.extractGtin13', () {
    test('EAN-13 valid dipakai apa adanya (Nutella)', () {
      expect(
        BarcodeUtils.extractGtin13('3017620422003'),
        '3017620422003',
      );
    });

    test('EAN-13 produk lokal 899... valid (Teh Botol Sosro)', () {
      expect(
        BarcodeUtils.extractGtin13('8996006858016'),
        '8996006858016',
      );
    });

    test('EAN-13 Kopiko valid', () {
      expect(
        BarcodeUtils.extractGtin13('8996001414002'),
        '8996001414002',
      );
    });

    test('UPC-A 12 digit di-pad jadi GTIN-13', () {
      // 089686120714: UPC-A Indomie (12 digit, digit check 4).
      expect(
        BarcodeUtils.extractGtin13('089686120714'),
        '0089686120714',
      );
    });

    test('EAN-8 valid di-pad jadi GTIN-13', () {
      // 12345670: EAN-8 contoh dengan digit check 0.
      expect(BarcodeUtils.extractGtin13('12345670'), '0000012345670');
    });

    test('GTIN-14 diawali 0 dibuang digit pertamanya', () {
      expect(
        BarcodeUtils.extractGtin13('03017620422003'),
        '3017620422003',
      );
    });

    test('QR GS1 Digital Link berisi GTIN-14', () {
      expect(
        BarcodeUtils.extractGtin13(
          'https://id.gs1.org/01/03017620422003/10/LOT1',
        ),
        '3017620422003',
      );
    });

    test('QR berisi teks dengan rangkaian GTIN-13', () {
      expect(
        BarcodeUtils.extractGtin13('GTIN 8996006858016'),
        '8996006858016',
      );
    });

    test('QR berisi URL biasa -> null (bukan kode produk)', () {
      expect(
        BarcodeUtils.extractGtin13('https://www.nutella.com/id/'),
        isNull,
      );
    });

    test('QR berisi teks biasa -> null', () {
      expect(BarcodeUtils.extractGtin13('Selamat! Kamu menang.'), isNull);
    });

    test('digit check salah -> null', () {
      // Nutella dengan digit terakhir diubah 3 -> 4.
      expect(BarcodeUtils.extractGtin13('3017620422004'), isNull);
    });

    test('kode terlalu pendek / kosong -> null', () {
      expect(BarcodeUtils.extractGtin13('12345'), isNull);
      expect(BarcodeUtils.extractGtin13(''), isNull);
      expect(BarcodeUtils.extractGtin13('   '), isNull);
    });

    test('spasi di ujung diabaikan', () {
      expect(
        BarcodeUtils.extractGtin13('  3017620422003\n'),
        '3017620422003',
      );
    });
  });

  group('BarcodeUtils.isValidGtin13', () {
    test('valid', () {
      expect(BarcodeUtils.isValidGtin13('3017620422003'), isTrue);
    });

    test('digit check salah', () {
      expect(BarcodeUtils.isValidGtin13('3017620422004'), isFalse);
    });

    test('bukan 13 digit', () {
      expect(BarcodeUtils.isValidGtin13('301762042200'), isFalse);
      expect(BarcodeUtils.isValidGtin13('30176204220034'), isFalse);
    });

    test('mengandung huruf', () {
      expect(BarcodeUtils.isValidGtin13('301762042200A'), isFalse);
    });
  });
}
