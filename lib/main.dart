import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'services/product_api.dart';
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
              'Contoh tampilan data, belum merupakan hasil scan.',
              style: TextStyle(fontSize: 12, color: mutedText),
            ),
            const SizedBox(height: 12),
            const ProductCard(
              name: 'Indomie Mi Goreng',
              subtitle: 'Data simulasi',
              category: 'Kurang sehat',
              icon: Icons.ramen_dining_rounded,
            ),
            const SizedBox(height: 12),
            const ProductCard(
              name: 'Produk makanan kemasan',
              subtitle: 'Contoh data produk',
              category: 'Belum dianalisis',
              icon: Icons.inventory_2_outlined,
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

  const ProductCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor = category == 'Kurang sehat'
        ? accentOrange
        : category == 'Sehat'
        ? primaryGreen
        : mutedText;

    return Container(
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
  }
}

// HALAMAN SCAN

class ScanPage extends StatelessWidget {
  const ScanPage({super.key});

  void showMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Fitur pemindaian akan kita aktifkan pada tahap berikutnya.',
        ),
      ),
    );
  }

  void showComingSoonMessage(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Fitur $feature akan diaktifkan pada tahap berikutnya.'),
      ),
    );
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

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto berhasil dipilih dan siap diproses.'),
        ),
      );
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

    // Tampilkan indikator saat aplikasi mencari data produk.
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Mencari informasi produk...')),
          ],
        ),
      ),
    );

    try {
      // Ambil data produk berdasarkan barcode dari Open Food Facts.
      final product = await ProductApi.getProductByBarcode(barcode);

      if (!context.mounted) return;

      // Tutup indikator loading.
      Navigator.of(context, rootNavigator: true).pop();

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

      // Tampilkan halaman hasil produk.
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (context) => ProductResultPage(
            barcode: barcode,
            product: product,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      // Tutup indikator loading jika permintaan API gagal.
      Navigator.of(context, rootNavigator: true).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil data produk: $e'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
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
                                  onTap: () => showMessage(context),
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
                                  onTap: () => showComingSoonMessage(
                                    context,
                                    'input manual',
                                  ),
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

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Riwayat Analisis',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: darkText,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Daftar contoh produk yang pernah dianalisis.',
            style: TextStyle(color: mutedText, fontSize: 14),
          ),
          const SizedBox(height: 24),
          const ProductCard(
            name: 'Indomie Mi Goreng',
            subtitle: 'Data simulasi',
            category: 'Kurang sehat',
            icon: Icons.ramen_dining_rounded,
          ),
          const SizedBox(height: 12),
          const ProductCard(
            name: 'Produk makanan kemasan',
            subtitle: 'Contoh data produk',
            category: 'Belum dianalisis',
            icon: Icons.inventory_2_outlined,
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: primaryGreen),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Data di halaman ini masih berupa simulasi. '
                    'Riwayat pemindaian nyata akan ditambahkan '
                    'setelah fitur scan dan penyimpanan dibuat.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: darkText,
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

// HALAMAN PROFIL

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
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
          const SettingTile(
            icon: Icons.storage_outlined,
            title: 'Penyimpanan lokal',
            subtitle: 'Direncanakan tersimpan di perangkat',
          ),
          const SettingTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privasi pengguna',
            subtitle: 'Aplikasi dapat digunakan tanpa akun',
          ),
          const SettingTile(
            icon: Icons.info_outline_rounded,
            title: 'Tentang NutriBuddy',
            subtitle: 'Prototipe analisis gizi produk kemasan',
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

  const SettingTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
        ],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Barcode'),
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (BarcodeCapture capture) {
              if (_hasReturned) return;

              final barcodes = capture.barcodes;
              if (barcodes.isEmpty) return;

              final String? code = barcodes.first.rawValue;

              if (code == null || code.trim().isEmpty) return;

              _hasReturned = true;
              Navigator.of(context).pop(code);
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
                'Arahkan kamera ke barcode pada kemasan produk',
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
