/// Mesin penilaian gizi NutriBuddy: **Nutrition Grade A–E** dan
/// **Nutrition Traffic Light** per 100 g.
///
/// Ini BUKAN Nutri-Score resmi — itu merek dagang dengan rumus dan
/// lisensi sendiri. Ini mesin penilaian transparan yang terinspirasi
/// Nutri-Score (poin negatif − poin positif) dan ambang Traffic Light
/// Food Standards Agency (UK). Rumusnya ditulis terbuka di bawah
/// supaya bisa dipertahankan di sidang skripsi.
///
/// ## Grade A–E
/// - Poin negatif (0–10 tiap komponen): energi, gula, lemak jenuh,
///   natrium (garam). Makin tinggi nilainya, makin banyak poin.
/// - Poin positif (0–5 tiap komponen): protein, serat.
/// - Skor = total negatif − total positif. Makin kecil skor, makin baik.
/// - Peta skor ke grade: ≤ −1 → A, 0–2 → B, 3–10 → C, 11–18 → D,
///   ≥ 19 → E (band yang sama dipakai Nutri-Score).
/// - Grade `null` bila data kurang: butuh minimal 2 dari 4 komponen
///   negatif (energi/gula/lemak jenuh/natrium) — kalau tidak, nilainya
///   tidak bisa dipertanggungjawabkan.
///
/// ## Traffic Light (per 100 g, ambang FSA UK)
/// - Lemak: hijau ≤ 3 g, kuning ≤ 17,5 g, merah > 17,5 g.
/// - Lemak jenuh: hijau ≤ 1,5 g, kuning ≤ 5 g, merah > 5 g.
/// - Gula: hijau ≤ 5 g, kuning ≤ 22,5 g, merah > 22,5 g.
/// - Garam: hijau ≤ 0,3 g, kuning ≤ 1,5 g, merah > 1,5 g.
///   Garam dihitung dari natrium: garam (g) = natrium (g) × 2,5.
///   Bila `salt_100g` tersedia langsung, itu yang dipakai.
///
/// Input: map `nutriments` datar yang sama dipakai `ProductResultPage`
/// (`energy-kcal_100g`, `sugars_100g`, ...). Semua method di sini
/// murni (tanpa I/O) supaya bisa diuji unit test.
enum TrafficLevel { green, amber, red }

extension TrafficLevelLabel on TrafficLevel {
  /// Label Bahasa Indonesia untuk level traffic light.
  String get label {
    switch (this) {
      case TrafficLevel.green:
        return 'Rendah';
      case TrafficLevel.amber:
        return 'Sedang';
      case TrafficLevel.red:
        return 'Tinggi';
    }
  }
}

class TrafficLight {
  /// Nama zat, mis. 'Lemak', 'Gula', 'Garam'.
  final String label;

  /// Nilai per 100 g.
  final double value;

  final String unit;
  final TrafficLevel level;

  const TrafficLight({
    required this.label,
    required this.value,
    required this.unit,
    required this.level,
  });
}

class NutritionAssessment {
  /// 'A'..'E', atau `null` bila data gizi kurang untuk menilai.
  final String? grade;

  /// Skor negatif-bersih (makin kecil makin baik), `null` bila
  /// grade juga `null`.
  final int? score;

  /// Traffic light untuk tiap zat yang nilainya tersedia.
  final List<TrafficLight> lights;

  /// Penjelasan satu kalimat untuk ditampilkan di UI.
  final String explanation;

  const NutritionAssessment({
    required this.grade,
    required this.score,
    required this.lights,
    required this.explanation,
  });
}

class NutritionGrade {
  /// Nilai ambang poin negatif (10 tingkat). Elemen ke-i adalah batas
  /// atas untuk i poin — nilai di atas batas terakhir = 10 poin.
  static const List<double> _energyThresholds = [
    80, 160, 240, 320, 400, 480, 560, 640, 720, 800,
  ];
  static const List<double> _sugarsThresholds = [
    4.5, 9, 13.5, 18, 22.5, 27, 31, 36, 40, 45,
  ];
  static const List<double> _saturatedFatThresholds = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  ];

  /// Natrium dalam mg (batas untuk 0..10 poin).
  static const List<double> _sodiumMgThresholds = [
    90, 180, 270, 360, 450, 540, 630, 720, 810, 900,
  ];

  /// Ambang poin positif (5 tingkat): protein dan serat.
  static const List<double> _proteinThresholds = [1.6, 3.2, 4.8, 6.4, 8];
  static const List<double> _fiberThresholds = [0.9, 1.9, 2.8, 3.7, 4.7];

  /// Nilai gizi dari map `nutriments` datar (`{key}_100g`, jatuh ke
  /// `{key}` bila tidak ada). `null` bila tidak tersedia.
  static double? _value(Map<String, dynamic> nutriments, String key) {
    final raw = nutriments['${key}_100g'] ?? nutriments[key];

    if (raw == null) return null;
    if (raw is num) return raw.toDouble();

    return double.tryParse(raw.toString().replaceAll(',', '.'));
  }

  /// Poin 0..[thresholds.length] dari [value] terhadap [thresholds]:
  /// 0 bila di bawah/equal batas pertama, dst.
  static int _points(double value, List<double> thresholds) {
    var points = 0;

    for (final limit in thresholds) {
      if (value > limit) points++;
    }

    return points;
  }

  /// Ambang traffic light (hijau/kuning) per zat, per 100 g.
  static TrafficLevel _lightLevel(double value, double green, double amber) {
    if (value <= green) return TrafficLevel.green;
    if (value <= amber) return TrafficLevel.amber;
    return TrafficLevel.red;
  }

  /// Nilai grade A–E + traffic light dari `nutriments` per 100 g.
  static NutritionAssessment assess(Map<String, dynamic> nutriments) {
    final energy = _value(nutriments, 'energy-kcal');
    final sugars = _value(nutriments, 'sugars');
    final saturatedFat = _value(nutriments, 'saturated-fat');
    final sodiumG = _value(nutriments, 'sodium');
    final saltG =
        _value(nutriments, 'salt') ??
        (sodiumG == null ? null : sodiumG * 2.5);
    final protein = _value(nutriments, 'proteins');
    final fiber = _value(nutriments, 'fiber');

    // --- Traffic light (hanya zat yang nilainya tersedia) ---
    final lights = <TrafficLight>[];
    final fat = _value(nutriments, 'fat');

    if (fat != null) {
      lights.add(
        TrafficLight(
          label: 'Lemak',
          value: fat,
          unit: 'g',
          level: _lightLevel(fat, 3, 17.5),
        ),
      );
    }

    if (saturatedFat != null) {
      lights.add(
        TrafficLight(
          label: 'Lemak jenuh',
          value: saturatedFat,
          unit: 'g',
          level: _lightLevel(saturatedFat, 1.5, 5),
        ),
      );
    }

    if (sugars != null) {
      lights.add(
        TrafficLight(
          label: 'Gula',
          value: sugars,
          unit: 'g',
          level: _lightLevel(sugars, 5, 22.5),
        ),
      );
    }

    if (saltG != null) {
      lights.add(
        TrafficLight(
          label: 'Garam',
          value: saltG,
          unit: 'g',
          level: _lightLevel(saltG, 0.3, 1.5),
        ),
      );
    }

    // --- Grade: butuh minimal 2 dari 4 komponen negatif ---
    final negatives = <double?>[
      energy,
      sugars,
      saturatedFat,
      sodiumG == null ? null : sodiumG * 1000,
    ];

    final presentNegatives = negatives.whereType<double>().length;

    if (presentNegatives < 2) {
      return NutritionAssessment(
        grade: null,
        score: null,
        lights: lights,
        explanation:
            'Data gizi belum cukup untuk menghitung Nutrition Grade '
            '(butuh minimal 2 dari: energi, gula, lemak jenuh, natrium).',
      );
    }

    var negativePoints = 0;

    if (energy != null) {
      negativePoints += _points(energy, _energyThresholds);
    }

    if (sugars != null) {
      negativePoints += _points(sugars, _sugarsThresholds);
    }

    if (saturatedFat != null) {
      negativePoints += _points(saturatedFat, _saturatedFatThresholds);
    }

    if (sodiumG != null) {
      negativePoints += _points(sodiumG * 1000, _sodiumMgThresholds);
    }

    var positivePoints = 0;

    if (protein != null) {
      positivePoints += _points(protein, _proteinThresholds);
    }

    if (fiber != null) {
      positivePoints += _points(fiber, _fiberThresholds);
    }

    final score = negativePoints - positivePoints;

    final String grade;

    if (score <= -1) {
      grade = 'A';
    } else if (score <= 2) {
      grade = 'B';
    } else if (score <= 10) {
      grade = 'C';
    } else if (score <= 18) {
      grade = 'D';
    } else {
      grade = 'E';
    }

    return NutritionAssessment(
      grade: grade,
      score: score,
      lights: lights,
      explanation:
          'Grade $grade dihitung dari energi, gula, lemak jenuh, dan '
          'natrium per 100 g (dikurangi protein dan serat). '
          'Ini penilaian NutriBuddy, bukan Nutri-Score resmi.',
    );
  }
}
