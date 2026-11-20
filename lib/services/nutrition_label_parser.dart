/// Parser teks hasil OCR label gizi -> map `nutriments` per 100 g
/// (format datar yang sama dipakai `ProductResultPage`).
///
/// Cara kerja: teks OCR dipecah per baris; tiap baris dicocokkan ke
/// zat gizi lewat kata kunci Bahasa Indonesia / Inggris (label di
/// Indonesia biasanya berbahasa Indonesia, kadang campur Inggris).
/// Angka pertama di baris itu diambil sebagai nilai, dengan satuan
/// yang tertulis (`kkal`/`kcal`/`g`/`mg`); desimal koma Indonesia
/// (`1,5 g`) ikut ditangani.
///
/// Batasan (jujur, buat skripsi):
/// - OCR tidak sempurna: hasil tergantung kualitas foto (cahaya,
///   fokus, label tegak lurus). Nilai yang terbaca sebaiknya
///   dicek ulang dengan label aslinya.
/// - Bila label menulis nilai "per sajian" (bukan per 100 g), parser
///   tetap memakai angka itu apa adanya — halaman hasil menampilkan
///   "per 100 g" sebagai asumsi. Foto label yang menulis kolom
///   "per 100 g" adalah kasus yang ditangani paling baik.
/// - Natrium dalam mg dikonversi ke gram (satuan yang dipakai
///   halaman hasil); garam (salt) dikonversi ke natrium (÷ 2,5).
///
/// Semua method di sini murni (tanpa I/O) supaya bisa diuji unit test.
class NutritionLabelParser {
  /// Kata kunci per zat: (kunci nutriments, daftar kata kunci).
  /// Urutan penting: kunci yang lebih panjang/spesifik dicek dulu
  /// (mis. 'lemak jenuh' sebelum 'lemak') supaya baris "Lemak jenuh
  /// 5 g" tidak salah masuk ke lemak total.
  static const List<(String, List<String>)> _keywords = [
    ('energy-kcal', ['energi', 'energy', 'kalori', 'calories', 'calorie']),
    (
      'saturated-fat',
      ['lemak jenuh', 'saturated fat', 'lemak jenuh total'],
    ),
    ('fat', ['lemak total', 'total fat', 'lemak']),
    ('carbohydrates', ['karbohidrat', 'carbohydrate', 'carbs']),
    ('sugars', ['gula', 'sugars', 'sugar']),
    ('proteins', ['protein']),
    ('fiber', ['serat', 'fiber', 'fibre']),
    ('sodium', ['natrium', 'sodium']),
    ('salt', ['garam', 'salt']),
  ];

  /// Satuan yang dipakai tiap zat di map hasil.
  static const Map<String, String> _units = {
    'energy-kcal': 'kcal',
    'carbohydrates': 'g',
    'sugars': 'g',
    'fat': 'g',
    'saturated-fat': 'g',
    'proteins': 'g',
    'fiber': 'g',
    'sodium': 'g',
    'salt': 'g',
  };

  /// Parse [text] hasil OCR menjadi map `nutriments` datar.
  /// Mengembalikan map kosong bila tidak ada zat yang terbaca.
  static Map<String, dynamic> parse(String text) {
    final nutriments = <String, dynamic>{};

    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim().toLowerCase();
      if (line.isEmpty) continue;

      // Zat apa yang dibicarakan baris ini? Kata kunci terpanjang
      // yang cocok menang — 'lemak jenuh' mengalahkan 'lemak'.
      String? matchedKey;
      var matchedLength = 0;

      for (final (key, words) in _keywords) {
        for (final word in words) {
          if (line.contains(word) && word.length > matchedLength) {
            matchedKey = key;
            matchedLength = word.length;
          }
        }
      }

      if (matchedKey == null) continue;

      // Jangan timpa zat yang sudah ketemu di baris sebelumnya —
      // baris pertama untuk satu zat biasanya baris nilainya.
      if (nutriments.containsKey('${matchedKey}_100g')) continue;

      final value = _extractValue(line, matchedKey);
      if (value == null) continue;

      nutriments['${matchedKey}_100g'] = value;
      nutriments['${matchedKey}_unit'] = _units[matchedKey]!;
    }

    // Normalisasi: garam -> natrium (halaman hasil memakai natrium).
    // Bila keduanya ada, natrium yang sudah terbaca yang dipakai.
    if (!nutriments.containsKey('sodium_100g') &&
        nutriments.containsKey('salt_100g')) {
      final salt = nutriments['salt_100g'] as double;
      nutriments['sodium_100g'] = salt / 2.5;
      nutriments['sodium_unit'] = 'g';
    }

    return nutriments;
  }

  /// Ambil angka + satuan dari satu baris untuk [key].
  /// Mengembalikan nilai per 100 g dalam satuan map hasil
  /// (`kcal` untuk energi, `g` untuk sisanya), atau `null`.
  static double? _extractValue(String line, String key) {
    // Angka: digit, boleh ada pemisah ribuan/desimal ('1.200', '1,5',
    // '22.00'). Diambil angka PERTAMA setelah kata kunci — angka
    // sebelum kata kunci (mis. nomor urut) diabaikan.
    final match = RegExp(r'(\d[\d.,]*)\s*(kkal|kcal|kal|kj|g|mg)?')
        .firstMatch(line);

    if (match == null) return null;

    var numberText = match.group(1)!;
    final unit = (match.group(2) ?? '').toLowerCase();

    // Desimal koma Indonesia: '1,5' -> 1.5. Titik ribuan
    // ('1.200') dibuang bila diikuti tepat 3 digit dan tidak ada
    // koma desimal — nilai gizi per 100 g jarang > 1000 kecuali
    // energi (kcal), jadi aturan ini aman untuk zat lain.
    if (numberText.contains(',') && numberText.contains('.')) {
      numberText = numberText.replaceAll('.', '').replaceAll(',', '.');
    } else if (numberText.contains(',')) {
      numberText = numberText.replaceAll(',', '.');
    } else if (RegExp(r'^\d+\.\d{3}$').hasMatch(numberText) &&
        key != 'energy-kcal') {
      numberText = numberText.replaceAll('.', '');
    }

    final value = double.tryParse(numberText);
    if (value == null) return null;

    // Konversi satuan ke satuan map hasil.
    if (key == 'energy-kcal') {
      if (unit == 'kj') return value / 4.184;
      return value; // kkal / kcal / kal / tanpa satuan -> kcal
    }

    if (unit == 'mg') return value / 1000; // mg -> g
    return value; // g / tanpa satuan -> g
  }

  /// Jumlah zat yang berhasil terbaca dari [text].
  static int foundCount(String text) {
    var count = 0;

    for (final key in parse(text).keys) {
      if (key.endsWith('_100g')) count++;
    }

    return count;
  }
}
