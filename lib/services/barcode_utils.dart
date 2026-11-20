/// Utilitas validasi kode produk hasil scan (EAN-13 / EAN-8 / UPC-A /
/// UPC-E) — termasuk QR yang berisi GTIN.
///
/// Masalah yang diperbaiki: sebelumnya `MobileScanner` menerima semua format
/// dan `rawValue` pertama langsung dilempar ke API. QR berisi URL/teks
/// (mis. link promo kemasan) diubah `FatSecretApi._toGtin13` menjadi
/// 13 digit sampah, lookup gagal diam-diam, dan user cuma melihat
/// "Produk tidak ditemukan" tanpa tahu penyebabnya.
///
/// Aturan di sini:
/// - Barcode garis EAN-13 / EAN-8 / UPC-A / UPC-E diterima bila digit
///   check-nya (EAN mod-10) cocok, lalu dinormalisasi ke GTIN-13.
/// - QR diterima HANYA bila isinya GTIN: digit murni, GS1 Digital Link
///   (`.../01/<GTIN-14>...`), atau teks berisi satu rangkaian digit GTIN.
///   QR berisi URL/teks biasa -> `null`, supaya UI bisa memberi pesan
///   "bukan kode produk", bukan malah memanggil API dengan kode sampah.
class BarcodeUtils {
  /// Ambil GTIN-13 dari nilai mentah hasil scan, atau `null` bila nilai
  /// itu bukan kode produk yang valid.
  static String? extractGtin13(String rawValue) {
    final trimmed = rawValue.trim();

    if (trimmed.isEmpty) return null;

    // 1. GS1 Digital Link: .../01/<14 digit GTIN>...
    //    Contoh: https://id.gs1.org/01/03017620422003/10/LOT1
    //    -> GTIN-14 diawali 0, buang digit pertama -> GTIN-13.
    final gs1 = RegExp(r'/01/(\d{14})(?!\d)').firstMatch(trimmed);

    if (gs1 != null) {
      final gtin14 = gs1.group(1)!;

      if (gtin14.startsWith('0')) {
        final candidate = gtin14.substring(1);

        if (isValidGtin13(candidate)) return candidate;
      }

      return null;
    }

    // 2. Digit murni: EAN-8 (8), UPC-A (12), EAN-13 (13),
    //    GTIN-14 diawali 0 (14).
    if (RegExp(r'^\d+$').hasMatch(trimmed)) {
      return _normalizeDigits(trimmed);
    }

    // 3. Teks berisi rangkaian digit GTIN (mis. QR "GTIN 8996006858016").
    //    Cari rangkaian 13 digit dulu, lalu 12 digit (UPC-A).
    for (final length in [13, 12]) {
      final run = RegExp(r'\d{' + length.toString() + r'}')
          .firstMatch(trimmed);

      if (run != null) {
        final normalized = _normalizeDigits(run.group(0)!);

        if (normalized != null) return normalized;
      }
    }

    return null;
  }

  /// `true` bila [value] 13 digit dan digit check EAN-nya cocok.
  static bool isValidGtin13(String value) {
    if (value.length != 13 || !_isDigits(value)) return false;

    return _hasValidCheckDigit(value);
  }

  /// Normalisasi digit murni ke GTIN-13, atau `null` bila panjang /
  /// digit check-nya tidak valid. Dipisah supaya bisa diuji langsung.
  static String? _normalizeDigits(String digits) {
    switch (digits.length) {
      case 8:
      case 12:
        // EAN-8 / UPC-A: digit check diperiksa dalam bentuk aslinya,
        // baru di-pad nol ke 13 digit (cara yang sama dipakai
        // `FatSecretApi._toGtin13`).
        if (!_hasValidCheckDigit(digits)) return null;

        return digits.padLeft(13, '0');
      case 13:
        return isValidGtin13(digits) ? digits : null;
      case 14:
        // GTIN-14: hanya diterima bila diawali 0 (kemasan satuan),
        // buang digit pertama lalu periksa sebagai GTIN-13.
        if (!digits.startsWith('0')) return null;

        final candidate = digits.substring(1);

        return isValidGtin13(candidate) ? candidate : null;
      default:
        return null;
    }
  }

  /// Digit check EAN (mod-10): dari kanan, tanpa digit check,
  /// bobot selang-seling 3, 1, 3, 1, ... Berlaku untuk EAN-8,
  /// UPC-A, EAN-13, dan GTIN-14.
  static bool _hasValidCheckDigit(String digits) {
    if (digits.length < 2 || !_isDigits(digits)) return false;

    var sum = 0;
    var weight3 = true;

    for (var i = digits.length - 2; i >= 0; i--) {
      final d = int.tryParse(digits[i]);

      if (d == null) return false;

      sum += d * (weight3 ? 3 : 1);
      weight3 = !weight3;
    }

    final check = (10 - (sum % 10)) % 10;

    return check == int.tryParse(digits[digits.length - 1]);
  }

  static bool _isDigits(String value) =>
      RegExp(r'^\d+$').hasMatch(value);
}
