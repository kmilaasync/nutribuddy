import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'services/barcode_utils.dart';
import 'services/fatsecret_api.dart';
import 'services/history_storage.dart';
import 'services/label_ocr.dart';
import 'services/nutrition_grade.dart';
import 'services/nutrition_label_parser.dart';
import 'services/proxy_config.dart';
import 'pages/product_result_page.dart';

const Color primaryGreen = Color(0xFF142B55);
const Color lightGreen = Color(0xFFEAF1FC);
const Color pageBackground = Color(0xFFF5F8FE);
const Color darkText = Color(0xFF12264A);
const Color mutedText = Color(0xFF7B879B);
const Color accentOrange = Color(0xFFFB8D6C);

void main() {
  runApp(const NutriBuddyApp());
}

class NutriBuddyApp extends StatelessWidget {
  const NutriBuddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriBuddy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: pageBackground,
        colorScheme: ColorScheme.fromSeed(seedColor: primaryGreen),
        fontFamily: 'serif',
      ),
      home: const NutriBuddyShell(),
    );
  }
}

class NutriBuddyShell extends StatefulWidget {
  const NutriBuddyShell({super.key});

  @override
  State<NutriBuddyShell> createState() => _NutriBuddyShellState();
}

class _NutriBuddyShellState extends State<NutriBuddyShell> {
  int selectedIndex = 0;

  void openTab(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onScan: () => openTab(1), onHistory: () => openTab(2)),
      const ScanPage(),
      const HistoryPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: openTab,
        backgroundColor: Colors.white,
        indicatorColor: lightGreen,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_rounded),
            selectedIcon: Icon(Icons.qr_code_scanner_rounded),
            label: 'Scan',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

/// Label kategori untuk kartu produk: 'Grade A'..'Grade E' bila gizinya
/// cukup dinilai, 'Belum dinilai' bila tidak.
String gradeLabelFor(Map<String, dynamic> product) {
  final nutriments = product['nutriments'];

  if (nutriments is! Map) return 'Belum dinilai';

  final grade = NutritionGrade.assess(
    Map<String, dynamic>.from(nutriments),
  ).grade;

  return grade == null ? 'Belum dinilai' : 'Grade $grade';
}

/// Subtitle kartu riwayat: 'Merek • 100 kkal / 100 g' (bagian yang
/// tersedia saja).
String historySubtitle(HistoryEntry entry) {
  final parts = <String>[];

  if (entry.brand.isNotEmpty) parts.add(entry.brand);

  final kcal = entry.caloriesPer100g;

  if (kcal != null) parts.add('${kcal.toStringAsFixed(0)} kkal / 100 g');

  if (parts.isEmpty) return 'Tanpa merek';

  return parts.join(' • ');
}

// BERANDA

class HomePage extends StatelessWidget {
  final VoidCallback onScan;
  final VoidCallback onHistory;

  const HomePage({super.key, required this.onScan, required this.onHistory});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: primaryGreen,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.eco_rounded,
                    color: Colors.white,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NutriBuddy',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                    Text(
                      'Teman Sehat di Kantong Semua Orang',
                      style: TextStyle(fontSize: 12, color: mutedText),
                    ),
                  ],
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: darkText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),
            const Text(
              'Kenali kandungan gizi,',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: darkText,
              ),
            ),
            const Text(
              'sebelum memilih produk.',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: darkText,
              ),
            ),
            const SizedBox(height: 9),
            const Text(
              'Periksa informasi gizi makanan kemasan '
              'melalui pemindaian barcode atau label.',
              style: TextStyle(fontSize: 14, height: 1.5, color: mutedText),
            ),
            const SizedBox(height: 24),

            // KARTU SCAN UTAMA
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [primaryGreen, Color(0xFF294A78)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(25),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Analisis produk sekarang',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Pindai barcode untuk memeriksa '
                    'informasi gizi produk.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onScan,
                      icon: const Icon(Icons.center_focus_strong_rounded),
                      label: const Text('Mulai Scan'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: primaryGreen,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // AKSI CEPAT
            const Text(
              'Akses cepat',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: darkText,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: QuickActionCard(
                    icon: Icons.camera_alt_outlined,
                    title: 'Foto Label',
                    subtitle: 'Label informasi gizi',
                    onTap: onScan,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: QuickActionCard(
                    icon: Icons.history_rounded,
                    title: 'Riwayat',
                    subtitle: 'Analisis sebelumnya',
                    onTap: onHistory,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ANALISIS TERAKHIR
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Analisis terakhir',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: darkText,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onHistory,
                  child: const Text(
                    'Lihat semua',
                    style: TextStyle(color: primaryGreen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Produk yang terakhir kamu analisis.',
              style: TextStyle(fontSize: 12, color: mutedText),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<HistoryEntry>>(
              // Future dibuat di build supaya daftar segar setiap kali
              // halaman ini tampil lagi (ganti tab me-rebuild shell).
              future: HistoryStorage.load(),
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final entries = snapshot.data ?? [];

                if (entries.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(19),
                    ),
                    child: const Text(
                      'Belum ada analisis. Pindai produk pertamamu '
                      'lewat tombol Scan di atas.',
                      style: TextStyle(color: mutedText, fontSize: 13),
                    ),
                  );
                }

                final recent = entries.take(3).toList();

                return Column(
                  children: [
                    for (var i = 0; i < recent.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      ProductCard(
                        name: recent[i].name,
                        subtitle: historySubtitle(recent[i]),
                        category: gradeLabelFor(recent[i].product),
                        icon: Icons.inventory_2_outlined,
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ProductResultPage(
                              barcode: recent[i].barcode,
                              product: recent[i].product,
                              source: recent[i].source,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

// KARTU AKSI CEPAT

class QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const QuickActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 27, color: primaryGreen),
              const SizedBox(height: 15),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: darkText,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: mutedText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// KARTU PRODUK

class ProductCard extends StatelessWidget {
  final String name;
  final String subtitle;
  final String category;
  final IconData icon;

  /// Bila diisi, kartu bisa diketuk (mis. buka lagi hasil analisis).
  final VoidCallback? onTap;

  const ProductCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor =
        category == 'Kurang sehat' ||
            category == 'Grade D' ||
            category == 'Grade E'
        ? accentOrange
        : category == 'Sehat' ||
                category == 'Grade A' ||
                category == 'Grade B'
            ? primaryGreen
            : mutedText;

    final card = Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        children: [
          Container(
            width: 53,
            height: 53,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: primaryGreen, size: 28),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(color: mutedText, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                category,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(19),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: card,
      ),
    );
  }
}

// HALAMAN SCAN

class ScanPage extends StatelessWidget {
  const ScanPage({super.key});

  /// Dialog loading untuk semua alur yang butuh jaringan / OCR.
  void _showLoadingDialog(BuildContext context, String message) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  void _closeLoadingDialog(BuildContext context) {
    Navigator.of(context, rootNavigator: true).pop();
  }

  /// Lookup barcode -> simpan ke riwayat -> tampilkan halaman hasil.
  /// Satu alur untuk scan kamera, galeri, dan input manual, supaya
  /// tidak ada jalur yang lupa menyimpan riwayat.
  Future<void> _lookupAndShowProduct(
    BuildContext context,
    String gtin, {
    required String source,
  }) async {
    _showLoadingDialog(context, 'Mencari informasi produk...');

    try {
      final product = await FatSecretApi.getProductByBarcode(gtin);

      if (!context.mounted) return;

      _closeLoadingDialog(context);

      if (product == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Produk tidak ditemukan. Silakan gunakan foto label gizi.',
            ),
          ),
        );
        return;
      }

      await HistoryStorage.add(
        HistoryEntry(
          barcode: gtin,
          product: product,
          scannedAt: DateTime.now(),
          source: source,
        ),
      );

      if (!context.mounted) return;

      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => ProductResultPage(
            barcode: gtin,
            product: product,
            source: source,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      _closeLoadingDialog(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil data produk: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  /// Foto label gizi: jepret label -> OCR (ML Kit, on-device) ->
  /// parse angka gizi -> tampilkan sebagai hasil analisis.
  Future<void> scanNutritionLabel(BuildContext context) async {
    try {
      final XFile? photo = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (!context.mounted || photo == null) return;

      _showLoadingDialog(context, 'Membaca label gizi...');

      late final String text;

      try {
        text = await LabelOcr.recognizeText(photo.path);
      } finally {
        if (context.mounted) _closeLoadingDialog(context);
      }

      if (!context.mounted) return;

      final nutriments = NutritionLabelParser.parse(text);
      final found = nutriments.keys
          .where((key) => key.endsWith('_100g'))
          .length;

      if (found < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak cukup info gizi yang terbaca dari label. '
              'Coba foto lebih dekat, tegak lurus, dengan cahaya cukup.',
            ),
            duration: Duration(seconds: 5),
          ),
        );
        return;
      }

      final product = <String, dynamic>{
        'code': 'OCR',
        'product_name': 'Produk dari label gizi',
        'generic_name': null,
        'brands': '',
        'quantity': 'per 100 g',
        'selected_images': null,
        'nutriments': nutriments,
        'ingredients_text': '',
      };

      await HistoryStorage.add(
        HistoryEntry(
          barcode: 'OCR',
          product: product,
          scannedAt: DateTime.now(),
          source: 'ocr',
        ),
      );

      if (!context.mounted) return;

      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => ProductResultPage(
            barcode: 'OCR',
            product: product,
            source: 'ocr',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membaca label: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  /// Input manual: ketik barcode (13 digit) atau nama produk.
  /// Barcode -> lookup langsung; nama -> cari di FatSecret, pilih
  /// dari daftar hasil, lalu tampilkan detailnya.
  Future<void> showManualInput(BuildContext context) async {
    final input = await showDialog<String>(
      context: context,
      builder: (_) => const _ManualInputDialog(),
    );

    if (!context.mounted || input == null) return;

    final query = input.trim();
    if (query.isEmpty) return;

    // Barcode (angka saja, check digit valid) -> lookup langsung.
    final gtin = BarcodeUtils.extractGtin13(query);

    if (gtin != null) {
      await _lookupAndShowProduct(context, gtin, source: 'manual');
      return;
    }

    // Angka saja tapi bukan GTIN valid -> beri tahu, jangan dilempar
    // ke pencarian nama (tidak akan ada hasilnya).
    if (RegExp(r'^\d+$').hasMatch(query)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Barcode tidak valid (digit check tidak cocok). '
            'Periksa lagi angkanya.',
          ),
          duration: Duration(seconds: 5),
        ),
      );
      return;
    }

    // Nama produk -> cari, lalu pilih dari daftar hasil.
    _showLoadingDialog(context, 'Mencari "$query"...');

    late final List<Map<String, String>> results;

    try {
      results = await FatSecretApi.searchProducts(query);
    } catch (e) {
      if (!context.mounted) return;

      _closeLoadingDialog(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mencari: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }

    if (!context.mounted) return;

    _closeLoadingDialog(context);

    if (results.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak ada produk bernama "$query". Coba kata kunci lain '
            'atau masukkan barcode.',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }

    final picked = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Hasil untuk "$query"'),
        children: [
          for (final item in results)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(item),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['food_name'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if ((item['brand_name'] ?? '').isNotEmpty)
                      Text(
                        item['brand_name']!,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    if (!context.mounted || picked == null) return;

    _showLoadingDialog(context, 'Mengambil detail produk...');

    try {
      final product =
          await FatSecretApi.getProductByFoodId(picked['food_id']!);

      if (!context.mounted) return;

      _closeLoadingDialog(context);

      if (product == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Detail produk tidak ditemukan.'),
          ),
        );
        return;
      }

      await HistoryStorage.add(
        HistoryEntry(
          barcode: '',
          product: product,
          scannedAt: DateTime.now(),
          source: 'manual',
        ),
      );

      if (!context.mounted) return;

      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => ProductResultPage(
            barcode: '',
            product: product,
            source: 'manual',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      _closeLoadingDialog(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil detail: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  Future<void> pickImageFromGallery(BuildContext context) async {
    try {
      final XFile? selectedImage = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (!context.mounted || selectedImage == null) return;

      final String? confirmedImagePath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (previewContext) => Scaffold(
            appBar: AppBar(
              title: const Text('Preview Foto'),
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
            ),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Expanded(
                      child: InteractiveViewer(
                        child: Image.file(
                          File(selectedImage.path),
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(previewContext, selectedImage.path);
                        },
                        icon: const Icon(Icons.upload_rounded),
                        label: const Text('Gunakan Foto'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      if (!context.mounted || confirmedImagePath == null) return;

      // Baca barcode dari foto (ML Kit di dalam mobile_scanner),
      // tanpa membuka kamera. Bila tidak ada barcode yang terbaca,
      // arahkan user ke foto label / input manual.
      _showLoadingDialog(context, 'Membaca barcode dari foto...');

      String? gtin;

      try {
        final controller = MobileScannerController();

        try {
          final capture =
              await controller.analyzeImage(confirmedImagePath);
          final barcodes = capture?.barcodes ?? [];

          for (final barcode in barcodes) {
            final code = barcode.rawValue;
            if (code == null) continue;

            gtin = BarcodeUtils.extractGtin13(code);
            if (gtin != null) break;
          }
        } finally {
          controller.dispose();
        }
      } finally {
        if (context.mounted) _closeLoadingDialog(context);
      }

      if (!context.mounted) return;

      if (gtin == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada barcode produk yang terbaca di foto ini. '
              'Coba foto label gizi atau input manual.',
            ),
            duration: Duration(seconds: 5),
          ),
        );
        return;
      }

      await _lookupAndShowProduct(context, gtin, source: 'galeri');
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal membuka galeri: $e')));
    }
  }

  Future<void> scanBarcode(BuildContext context) async {
    // Buka halaman scanner dan ambil barcode yang terbaca.
    final String? barcode = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (context) => const BarcodeScannerPage(),
      ),
    );

    if (!context.mounted || barcode == null) return;

    // Pertahanan terakhir sebelum memanggil API: kode harus GTIN yang
    // valid (EAN-13 / EAN-8 / UPC-A). QR berisi URL/teks atau kode lain
    // yang lolos dari halaman scanner tidak boleh sampai ke API —
    // sebelumnya nilai seperti itu diubah jadi 13 digit sampah dan
    // berakhir "Produk tidak ditemukan" tanpa penjelasan.
    final gtin = BarcodeUtils.extractGtin13(barcode);

    if (gtin == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kode yang ter-scan bukan barcode produk. '
            'Pindai barcode garis (EAN/UPC) pada kemasan, '
            'bukan QR berisi link.',
          ),
          duration: Duration(seconds: 5),
        ),
      );
      return;
    }

    // Tampilkan indikator saat aplikasi mencari data produk,
    // lalu simpan ke riwayat dan tampilkan halaman hasil.
    await _lookupAndShowProduct(context, gtin, source: 'barcode');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          // Dekorasi latar belakang yang lembut.
          Positioned(
            top: 150,
            right: -100,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.32),
              ),
            ),
          ),
          Positioned(
            bottom: -75,
            left: -55,
            child: Container(
              width: 380,
              height: 190,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F1FF).withValues(alpha: 0.75),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(160),
                  topRight: Radius.circular(120),
                  bottomRight: Radius.circular(40),
                  bottomLeft: Radius.circular(40),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            right: -110,
            child: Container(
              width: 360,
              height: 190,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(150),
              ),
            ),
          ),

          // Konten utama halaman Scan.
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
            child: Column(
              children: [
                const Text(
                  'Scan Produk',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 31,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pilih metode sesuai kebutuhanmu',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: darkText),
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final double scale = (constraints.maxHeight / 420)
                            .clamp(0.72, 1.0)
                            .toDouble();

                        final double clusterWidth = constraints.maxWidth;
                        final double optionSize =
                            (clusterWidth * 0.40)
                                .clamp(112.0, 145.0)
                                .toDouble() *
                            scale;
                        final double centerSize = optionSize * 1.30;
                        final double clusterHeight = optionSize * 3.0;

                        return SizedBox(
                          width: clusterWidth,
                          height: clusterHeight,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Garis lengkung putus-putus di sekitar tombol scanner utama.
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: CustomPaint(
                                    painter: _DashedScanOrbitPainter(
                                      center: Offset(
                                        clusterWidth / 2,
                                        clusterHeight / 2,
                                      ),
                                      radius: centerSize / 2 + 22,
                                    ),
                                  ),
                                ),
                              ),

                              // Kiri atas: Foto Label Gizi.
                              Positioned(
                                left: 0,
                                top: 0,
                                child: _ScanOptionButton(
                                  size: optionSize,
                                  label: 'Foto\nLabel Gizi',
                                  icon: Icons.camera_alt_rounded,
                                  backgroundColor: const Color(0xFFE7F0FF),
                                  onTap: () => scanNutritionLabel(context),
                                ),
                              ),

                              // Kanan atas: Pilih dari Galeri.
                              Positioned(
                                right: 0,
                                top: 0,
                                child: _ScanOptionButton(
                                  size: optionSize,
                                  label: 'Pilih dari\nGaleri',
                                  icon: Icons.image_rounded,
                                  backgroundColor: const Color(0xFFDDF8F1),
                                  onTap: () => pickImageFromGallery(context),
                                ),
                              ),

                              // Kiri bawah: Scan Barcode.
                              Positioned(
                                left: 0,
                                bottom: 0,
                                child: _ScanOptionButton(
                                  size: optionSize,
                                  label: 'Scan\nBarcode',
                                  icon: Icons.document_scanner_rounded,
                                  backgroundColor: const Color(0xFFFFF0DF),
                                  onTap: () => scanBarcode(context),
                                ),
                              ),

                              // Kanan bawah: Input Manual.
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: _ScanOptionButton(
                                  size: optionSize,
                                  label: 'Input\nManual',
                                  icon: Icons.keyboard_rounded,
                                  backgroundColor: const Color(0xFFF0E9FF),
                                  onTap: () => showManualInput(context),
                                ),
                              ),

                              // Tombol scanner utama di tengah.
                              Positioned(
                                left: (clusterWidth - centerSize) / 2,
                                top: (clusterHeight - centerSize) / 2,
                                child: _CentralScanButton(
                                  size: centerSize,
                                  onTap: () => scanBarcode(context),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Menggambar empat garis lengkung halus di sekitar tombol scanner tengah.
class _DashedScanOrbitPainter extends CustomPainter {
  final Offset center;
  final double radius;

  const _DashedScanOrbitPainter({required this.center, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8BBEFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);

    final startAngles = [
      -math.pi / 2 - 0.23,
      -0.23,
      math.pi / 2 - 0.23,
      math.pi - 0.23,
    ];

    const sweepAngle = 0.46;

    for (final startAngle in startAngles) {
      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedScanOrbitPainter oldDelegate) {
    return oldDelegate.center != center || oldDelegate.radius != radius;
  }
}

// Tombol pilihan berbentuk lingkaran pada halaman Scan.
class _ScanOptionButton extends StatelessWidget {
  final double size;
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final VoidCallback onTap;

  const _ScanOptionButton({
    required this.size,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: backgroundColor,
        elevation: 7,
        shadowColor: const Color(0x22314D80),
        shape: CircleBorder(
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.85),
            width: 2,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: size * 0.27, color: darkText),
                SizedBox(height: size * 0.055),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: size * 0.105,
                    height: 1.12,
                    fontWeight: FontWeight.w800,
                    color: darkText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Tombol scanner utama berbentuk lingkaran biru.
class _CentralScanButton extends StatelessWidget {
  final double size;
  final VoidCallback onTap;

  const _CentralScanButton({required this.size, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        shape: const CircleBorder(),
        elevation: 10,
        shadowColor: const Color(0x663B9DFF),
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF4DAAFF), Color(0xFF0750B8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.9),
              width: 3,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x443B9DFF),
                blurRadius: 22,
                spreadRadius: 3,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Center(
              child: Icon(
                Icons.document_scanner_rounded,
                size: size * 0.45,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// HALAMAN RIWAYAT

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text(
          'Seluruh produk yang pernah dianalisis akan dihapus '
          'dari perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await HistoryStorage.clear();
    setState(() {});

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Riwayat sudah dihapus.')),
    );
  }

  String _dateLabel(DateTime when) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(when.year, when.month, when.day);
    final diff = today.difference(day).inDays;

    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';

    return '${when.day}/${when.month}/${when.year}';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      // Future dibuat di build supaya daftar segar setiap kali
      // halaman ini tampil lagi (ganti tab me-rebuild shell).
      child: FutureBuilder<List<HistoryEntry>>(
        future: HistoryStorage.load(),
        builder: (context, snapshot) {
          final entries = snapshot.data ?? [];

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Riwayat Analisis',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                  ),
                  if (entries.isNotEmpty)
                    TextButton(
                      onPressed: _confirmClear,
                      child: const Text('Hapus semua'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                entries.isEmpty
                    ? 'Produk yang pernah dianalisis akan muncul di sini.'
                    : '${entries.length} produk pernah dianalisis.',
                style: const TextStyle(color: mutedText, fontSize: 14),
              ),
              const SizedBox(height: 24),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (entries.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 48,
                        color: mutedText,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Belum ada riwayat.',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: darkText,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Pindai barcode, foto label, atau masukkan '
                        'produk secara manual — hasilnya tersimpan '
                        'otomatis di sini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: mutedText, fontSize: 13),
                      ),
                    ],
                  ),
                )
              else
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  Dismissible(
                    key: ValueKey(
                      '${entries[i].barcode}_'
                      '${entries[i].scannedAt.toIso8601String()}',
                    ),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      decoration: BoxDecoration(
                        color: Colors.red.shade400,
                        borderRadius: BorderRadius.circular(19),
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.white,
                      ),
                    ),
                    onDismissed: (_) async {
                      await HistoryStorage.remove(entries[i]);
                      if (mounted) setState(() {});
                    },
                    child: ProductCard(
                      name: entries[i].name,
                      subtitle:
                          '${historySubtitle(entries[i])} • '
                          '${_dateLabel(entries[i].scannedAt)}',
                      category: gradeLabelFor(entries[i].product),
                      icon: Icons.inventory_2_outlined,
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProductResultPage(
                            barcode: entries[i].barcode,
                            product: entries[i].product,
                            source: entries[i].source,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}

// HALAMAN PROFIL

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int? _historyCount;

  @override
  void initState() {
    super.initState();
    _refreshCount();
  }

  Future<void> _refreshCount() async {
    final entries = await HistoryStorage.load();

    if (!mounted) return;

    setState(() {
      _historyCount = entries.length;
    });
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus semua riwayat?'),
        content: const Text(
          'Seluruh produk yang pernah dianalisis akan dihapus '
          'dari perangkat ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await HistoryStorage.clear();
    await _refreshCount();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Riwayat sudah dihapus.')),
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tentang NutriBuddy'),
        content: Text(
          'NutriBuddy 1.0.0 — prototipe analisis gizi produk kemasan '
          'untuk tugas akhir.\n\n'
          'Data gizi diambil lewat proxy server NutriBuddy '
          '(${ProxyConfig.baseUrl}) dari FatSecret, FoodBase, dan '
          'Open Food Facts. Kredensial provider tidak pernah '
          'disimpan di aplikasi.\n\n'
          'Penilaian Grade A–E dan Traffic Light dihitung di '
          'perangkat dari nilai gizi per 100 g (mesin penilaian '
          'NutriBuddy, bukan Nutri-Score resmi).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storageSubtitle = _historyCount == null
        ? 'Memuat…'
        : _historyCount == 0
            ? 'Belum ada produk tersimpan'
            : '$_historyCount produk tersimpan di perangkat';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Profil & Pengaturan',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: darkText,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: primaryGreen,
              borderRadius: BorderRadius.circular(23),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 29,
                  backgroundColor: Colors.white24,
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengguna NutriBuddy',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Mode tanpa login',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          const Text(
            'Pengaturan aplikasi',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: darkText,
            ),
          ),
          const SizedBox(height: 12),
          SettingTile(
            icon: Icons.storage_outlined,
            title: 'Penyimpanan lokal',
            subtitle: storageSubtitle,
          ),
          SettingTile(
            icon: Icons.delete_outline_rounded,
            title: 'Hapus riwayat',
            subtitle: 'Hapus semua produk yang pernah dianalisis',
            onTap: _confirmClearHistory,
          ),
          const SettingTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privasi pengguna',
            subtitle: 'Aplikasi dapat digunakan tanpa akun',
          ),
          SettingTile(
            icon: Icons.info_outline_rounded,
            title: 'Tentang NutriBuddy',
            subtitle: 'Prototipe analisis gizi produk kemasan',
            onTap: _showAbout,
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'NutriBuddy • Versi 1.0.0',
              style: TextStyle(color: mutedText, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  /// Bila diisi, tile bisa diketuk (mis. hapus riwayat, tentang).
  final VoidCallback? onTap;

  const SettingTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: primaryGreen, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: darkText,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: mutedText),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right_rounded,
              color: mutedText,
            ),
        ],
      ),
    );

    if (onTap == null) return tile;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: tile,
      ),
    );
  }
}

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  bool _hasReturned = false;
  DateTime? _lastRejectShownAt;

  // Hanya format kode produk yang dideteksi kamera. QR tetap diizinkan
  // supaya QR berisi GTIN (mis. GS1 Digital Link) bisa jalan — tapi QR
  // berisi URL/teks biasa ditolak di `onDetect`, bukan dilempar ke API.
  final MobileScannerController _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.qrCode,
    ],
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _rejectCode(String message) {
    // Kamera mengirim frame berkali-kali per detik — tanpa throttle,
    // snackbar yang sama akan menumpuk. Tampilkan lagi maksimal
    // sekali tiap 3 detik, dan tetap lanjut memindai.
    final now = DateTime.now();

    if (_lastRejectShownAt != null &&
        now.difference(_lastRejectShownAt!).inSeconds < 3) {
      return;
    }

    _lastRejectShownAt = now;

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Barcode'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        actions: [
          // Tombol senter untuk kemasan di tempat gelap.
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final isTorchOn = state.torchState == TorchState.on;

              return IconButton(
                onPressed: () => _controller.toggleTorch(),
                icon: Icon(
                  isTorchOn ? Icons.flash_on : Icons.flash_off,
                  color: Colors.white,
                ),
                tooltip: isTorchOn ? 'Matikan senter' : 'Nyalakan senter',
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            // Izin kamera ditolak / kamera tidak tersedia: tampilkan
            // penjelasan, bukan error mentah dari plugin.
            errorBuilder: (context, error) => Container(
              color: pageBackground,
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.no_photography_rounded,
                      size: 64,
                      color: primaryGreen,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Kamera tidak bisa dibuka',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Periksa izin kamera untuk NutriBuddy di pengaturan '
                      'perangkat, lalu coba lagi. (${error.errorCode.name})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: mutedText),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Kembali'),
                    ),
                  ],
                ),
              ),
            ),
            onDetect: (BarcodeCapture capture) {
              if (_hasReturned) return;

              final barcodes = capture.barcodes;
              if (barcodes.isEmpty) return;

              // Periksa semua kode yang terdeteksi di frame ini, bukan
              // cuma yang pertama — frame bisa berisi QR promo di
              // samping barcode produk.
              for (final barcode in barcodes) {
                final String? code = barcode.rawValue;

                if (code == null || code.trim().isEmpty) continue;

                final gtin = BarcodeUtils.extractGtin13(code);

                if (gtin == null) {
                  if (barcode.format == BarcodeFormat.qrCode) {
                    _rejectCode(
                      'QR ini bukan kode produk. Pindai barcode garis '
                      '(EAN/UPC) pada kemasan.',
                    );
                  } else {
                    _rejectCode(
                      'Kode yang ter-scan bukan barcode produk yang valid.',
                    );
                  }

                  continue;
                }

                _hasReturned = true;
                Navigator.of(context).pop(gtin);
                return;
              }
            },
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Arahkan kamera ke barcode garis (EAN/UPC) pada kemasan produk',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog Input Manual.
///
/// PENTING: [TextEditingController] harus dimiliki widget ini sendiri dan
/// di-dispose di [State.dispose] — BUKAN di-dispose pemanggil setelah
/// `showDialog` selesai. `showDialog` selesai saat dialog di-pop, tapi
/// rutenya masih menganimasikan keluar (~300 ms) dan TextField di dalamnya
/// masih hidup; dispose di saat itu membuat TextField memakai controller
/// yang sudah mati ("used after being disposed"), dan error itu merusak
/// element tree sampai memicu assertion `_dependents.isEmpty`
/// (layar merah — dites 21 Nov 2026, lihat
/// test/manual_input_red_screen_test.dart).
class _ManualInputDialog extends StatefulWidget {
  const _ManualInputDialog();

  @override
  State<_ManualInputDialog> createState() => _ManualInputDialogState();
}

class _ManualInputDialogState extends State<_ManualInputDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Input Manual'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: 'Barcode (13 digit) atau nama produk',
          border: OutlineInputBorder(),
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Cari'),
        ),
      ],
    );
  }
}
