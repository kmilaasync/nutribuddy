import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Satu entri riwayat: hasil analisis satu produk, tersimpan lokal
/// di perangkat (SharedPreferences, tanpa akun, tanpa server).
///
/// Yang disimpan adalah map produk LENGKAP (bentuk yang dimengerti
/// `ProductResultPage`) supaya entri riwayat bisa dibuka lagi tanpa
/// memanggil API. Maksimal 50 entri, paling baru di depan; scan ulang
/// produk yang sama memperbarui entrinya, bukan menduplikasi.
class HistoryEntry {
  /// Barcode GTIN-13, atau 'OCR' untuk hasil foto label (tanpa
  /// barcode), atau '' untuk hasil pencarian nama manual.
  final String barcode;

  /// Map produk lengkap (product_name, brands, nutriments, ...).
  final Map<String, dynamic> product;

  final DateTime scannedAt;

  /// Asal analisis: 'barcode' | 'galeri' | 'ocr' | 'manual'.
  final String source;

  const HistoryEntry({
    required this.barcode,
    required this.product,
    required this.scannedAt,
    required this.source,
  });

  String get name {
    final value = product['product_name'] ?? product['generic_name'];
    return value?.toString() ?? 'Produk tidak diketahui';
  }

  String get brand => (product['brands'] ?? '').toString();

  /// Kalori per 100 g, bila tersedia.
  double? get caloriesPer100g {
    final nutriments = product['nutriments'];

    if (nutriments is! Map) return null;

    final raw =
        nutriments['energy-kcal_100g'] ?? nutriments['energy-kcal'];

    if (raw is num) return raw.toDouble();

    return double.tryParse(raw?.toString() ?? '');
  }

  Map<String, dynamic> toJson() => {
    'barcode': barcode,
    'product': product,
    'scannedAt': scannedAt.toIso8601String(),
    'source': source,
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    return HistoryEntry(
      barcode: json['barcode']?.toString() ?? '',
      product: Map<String, dynamic>.from(json['product'] as Map? ?? {}),
      scannedAt:
          DateTime.tryParse(json['scannedAt']?.toString() ?? '') ??
          DateTime.now(),
      source: json['source']?.toString() ?? 'barcode',
    );
  }
}

class HistoryStorage {
  static const String _key = 'nutribuddy_history_v1';

  /// Batas entri yang disimpan (paling baru dipertahankan).
  static const int maxEntries = 50;

  /// Muat semua entri, paling baru dulu. [] bila belum ada.
  static Future<List<HistoryEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(_key) ?? '');
  }

  /// Simpan satu hasil analisis. Bila barcode yang sama sudah ada,
  /// entri lama diganti (tetap satu entri per produk).
  static Future<void> add(HistoryEntry entry) async {
    final entries = await load();
    entries.removeWhere((e) => e.barcode == entry.barcode);
    entries.insert(0, entry);

    final trimmed = entries.length > maxEntries
        ? entries.sublist(0, maxEntries)
        : entries;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(trimmed));
  }

  /// Hapus satu entri (berdasarkan barcode + waktu scan).
  static Future<void> remove(HistoryEntry entry) async {
    final entries = await load();
    entries.removeWhere(
      (e) =>
          e.barcode == entry.barcode &&
          e.scannedAt.isAtSameMomentAs(entry.scannedAt),
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, encode(entries));
  }

  /// Hapus seluruh riwayat.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Encode daftar entri ke string JSON (murni, bisa diuji tanpa
  /// plugin).
  static String encode(List<HistoryEntry> entries) {
    return jsonEncode(entries.map((e) => e.toJson()).toList());
  }

  /// Decode string JSON ke daftar entri. Rusak/kosong -> [].
  static List<HistoryEntry> decode(String raw) {
    if (raw.isEmpty) return [];

    try {
      final data = jsonDecode(raw);

      if (data is! List) return [];

      return data
          .whereType<Map<String, dynamic>>()
          .map(HistoryEntry.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}
