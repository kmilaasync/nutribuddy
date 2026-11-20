import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// OCR label gizi dengan ML Kit Text Recognition (on-device, tanpa
/// jaringan — model latin sudah termasuk di aplikasi).
///
/// Dipakai halaman Scan > Foto Label Gizi: foto label informasi gizi,
/// teksnya dibaca, lalu [NutritionLabelParser] mengubah teks itu
/// menjadi angka gizi per 100 g.
///
/// Batasan: akurasi tergantung kualitas foto (cahaya, fokus, label
/// tegak lurus, tidak terlipat). Hasil OCR selalu ditampilkan apa
/// adanya; nilai yang terbaca sebaiknya dicek ulang dengan label
/// aslinya — lihat catatan di [NutritionLabelParser].
class LabelOcr {
  /// Baca semua teks dari foto di [imagePath]. Mengembalikan teks
  /// mentah (baris dipisah '\n'); string kosong bila tidak ada teks
  /// yang terbaca. Melempar Exception bila ML Kit gagal (mis. model
  /// belum siap / foto rusak).
  static Future<String> recognizeText(String imagePath) async {
    final recognizer = TextRecognizer(
      script: TextRecognitionScript.latin,
    );

    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);
      return recognized.text;
    } finally {
      await recognizer.close();
    }
  }
}
