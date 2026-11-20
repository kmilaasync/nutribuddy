
import 'package:flutter/material.dart';

import '../services/nutrition_grade.dart';

class ProductResultPage extends StatelessWidget {
  final String barcode;
  final Map<String, dynamic> product;

  /// Asal analisis: 'barcode' | 'galeri' | 'ocr' | 'manual'.
  /// Menentukan label sumber yang ditampilkan (OCR tidak punya
  /// barcode, hasil pencarian nama juga tidak).
  final String source;

  const ProductResultPage({
    super.key,
    required this.barcode,
    required this.product,
    this.source = 'barcode',
  });

  /// Label sumber di bawah nama produk.
  String? get sourceLabel {
    switch (source) {
      case 'ocr':
        return 'Sumber: Foto label gizi (OCR)';
      case 'manual':
        return barcode.isEmpty
            ? 'Sumber: Pencarian nama'
            : 'Barcode: $barcode';
      case 'galeri':
        return 'Barcode: $barcode (dari foto galeri)';
      default:
        return 'Barcode: $barcode';
    }
  }

  static const Color navy = Color(0xFF172F59);
  static const Color background = Color(0xFFF4F7FF);

  String get productName {
    return (product['product_name'] ??
            product['generic_name'] ??
            'Nama produk tidak tersedia')
        .toString();
  }

  String get brand {
    return (product['brands'] ?? 'Merek tidak tersedia').toString();
  }

  String get quantity {
    return (product['quantity'] ?? '').toString();
  }

  String? get imageUrl {
    final selected = product['selected_images'];

    if (selected is Map) {
      final front = selected['front'];

      if (front is Map) {
        final display = front['display'];

        if (display is Map) {
          for (final value in display.values) {
            if (value is String && value.startsWith('http')) {
              return value;
            }
          }
        }
      }
    }

    return null;
  }

  // FatSecret dipetakan ke map datar `nutriments` per 100 g
  // (mis. sugars_100g: 56.3, sugars_unit: "g") oleh
  // `FatSecretApi.toProductMap`, supaya halaman ini tidak perlu diubah.
  // Format lama (map `nutrition.aggregated_set.nutrients`) tetap
  // didukung sebagai fallback.
  Map<String, dynamic> get nutrition {
    final nutriments = product['nutriments'];

    if (nutriments is Map && nutriments.isNotEmpty) {
      return Map<String, dynamic>.from(nutriments);
    }

    final data = product['nutrition'];

    if (data is Map) {
      final aggregated = data['aggregated_set'];

      if (aggregated is Map) {
        final nutrients = aggregated['nutrients'];

        if (nutrients is Map) {
          return Map<String, dynamic>.from(nutrients);
        }
      }
    }

    return {};
  }

  String get nutritionPer {
    // Nilai `nutriments` dinyatakan per 100 g (dikonversi di
    // `FatSecretApi.toProductMap` dari sajian FatSecret).
    if (product['nutriments'] is Map &&
        (product['nutriments'] as Map).isNotEmpty) {
      return '100 g';
    }

    final data = product['nutrition'];

    if (data is Map) {
      final aggregated = data['aggregated_set'];

      if (aggregated is Map) {
        return (aggregated['per'] ?? 'Tak diketahui').toString();
      }
    }

    return 'Tak diketahui';
  }

  String nutrientValue(String key) {
    final item = nutrition[key];

    if (item is Map) {
      final value = item['value'] ?? item['value_computed'];
      final unit = item['unit'] ?? '';

      if (value != null) {
        return '$value${unit.toString().isNotEmpty ? ' $unit' : ''}';
      }
    }

    // Format datar `nutriments`: nilai ada di `{key}_value`
    // (atau `{key}_100g`, atau langsung `{key}`), satuan di `{key}_unit`.
    final value = nutrition['${key}_value'] ??
        nutrition['${key}_100g'] ??
        item;
    final unit = nutrition['${key}_unit'] ?? '';

    if (value != null) {
      return '$value${unit.toString().isNotEmpty ? ' $unit' : ''}';
    }

    return 'Tidak tersedia';
  }

  int get completenessCount {
    final checks = [
      productName != 'Nama produk tidak tersedia',
      brand != 'Merek tidak tersedia',
      imageUrl != null,
      nutrition.isNotEmpty,
      (product['ingredients_text'] ?? '').toString().isNotEmpty,
    ];

    return checks.where((value) => value).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text('Hasil Analisis'),
        backgroundColor: navy,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Identitas produk
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    if (imageUrl != null)
                      Image.network(
                        imageUrl!,
                        height: 170,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Icon(
                              Icons.fastfood,
                              size: 90,
                              color: navy,
                            ),
                      )
                    else
                      const Icon(
                        Icons.fastfood,
                        size: 90,
                        color: navy,
                      ),

                    const SizedBox(height: 15),

                    Text(
                      productName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      brand,
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 14,
                      ),
                    ),

                    if (quantity.isNotEmpty)
                      Text(
                        quantity,
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),

                    const SizedBox(height: 8),

                    if (sourceLabel != null)
                      Text(
                        sourceLabel!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Informasi gizi
              const Text(
                'Informasi Kandungan Gizi',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                'Data berdasarkan: $nutritionPer',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    nutrientRow(
                      'Energi',
                      nutrientValue('energy-kcal'),
                    ),
                    nutrientRow(
                      'Karbohidrat',
                      nutrientValue('carbohydrates'),
                    ),
                    nutrientRow(
                      'Gula',
                      nutrientValue('sugars'),
                    ),
                    nutrientRow(
                      'Lemak total',
                      nutrientValue('fat'),
                    ),
                    nutrientRow(
                      'Lemak jenuh',
                      nutrientValue('saturated-fat'),
                    ),
                    nutrientRow(
                      'Protein',
                      nutrientValue('proteins'),
                    ),
                    nutrientRow(
                      'Serat',
                      nutrientValue('fiber'),
                    ),
                    nutrientRow(
                      'Natrium',
                      nutrientValue('sodium'),
                      last: true,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // Kelengkapan data
              const Text(
                'Data Quality Indicator',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$completenessCount dari 5 informasi tersedia',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: navy,
                      ),
                    ),

                    const SizedBox(height: 12),

                    LinearProgressIndicator(
                      value: completenessCount / 5,
                      minHeight: 9,
                      backgroundColor: Colors.grey.shade200,
                      color: const Color(0xFF2874C8),
                      borderRadius: BorderRadius.circular(10),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      'Indikator ini menunjukkan kelengkapan '
                      'informasi yang berhasil diperoleh, '
                      'bukan jaminan akurasi data.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Nutrition Grade & Traffic Light
              const Text(
                'Nutrition Grade & Traffic Light',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),

              const SizedBox(height: 10),

              _GradeSection(nutrition: nutrition),
            ],
          ),
        ),
      ),
    );
  }

  Widget nutrientRow(
    String label,
    String value, {
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: Colors.grey.shade200,
                ),
              ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: navy,
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu Nutrition Grade A–E + Traffic Light.
///
/// Grade dihitung [NutritionGrade] dari nutrisi per 100 g; bila data
/// kurang, tampil penjelasan kenapa belum bisa dinilai (bukan grade
/// palsu).
class _GradeSection extends StatelessWidget {
  final Map<String, dynamic> nutrition;

  const _GradeSection({required this.nutrition});

  static const Map<String, Color> _gradeColors = {
    'A': Color(0xFF2E9E5B),
    'B': Color(0xFF7AC74F),
    'C': Color(0xFFF2C230),
    'D': Color(0xFFF08A24),
    'E': Color(0xFFE4572E),
  };

  static const Map<TrafficLevel, Color> _lightColors = {
    TrafficLevel.green: Color(0xFF2E9E5B),
    TrafficLevel.amber: Color(0xFFF2C230),
    TrafficLevel.red: Color(0xFFE4572E),
  };

  @override
  Widget build(BuildContext context) {
    final assessment = NutritionGrade.assess(nutrition);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: assessment.grade == null
          ? Text(
              assessment.explanation,
              style: const TextStyle(
                color: ProductResultPage.navy,
                fontSize: 13,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _gradeColors[assessment.grade],
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          assessment.grade!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nutrition Grade ${assessment.grade}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              color: ProductResultPage.navy,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Skor penilaian: ${assessment.score} '
                            '(makin kecil makin baik)',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (assessment.lights.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Traffic Light (per 100 g)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: ProductResultPage.navy,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final light in assessment.lights)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: _lightColors[light.level],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              light.label,
                              style: const TextStyle(
                                fontSize: 14,
                                color: ProductResultPage.navy,
                              ),
                            ),
                          ),
                          Text(
                            '${light.value.toStringAsFixed(light.value.truncateToDouble() == light.value ? 0 : 1)} ${light.unit}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: ProductResultPage.navy,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            light.level.label,
                            style: TextStyle(
                              color: _lightColors[light.level],
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                Text(
                  assessment.explanation,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
    );
  }
}
