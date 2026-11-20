import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reproduksi bug layar merah saat Input Manual (Jun, 21 Nov 2026 02:56 WIB):
/// ketik barcode -> Cari -> layar merah
/// "'package:flutter/src/widgets/framework.dart': Failed assertion:
/// line 6286 pos 12: '_dependents.isEmpty': is not true."
/// lalu snackbar "Produk tidak ditemukan".
///
/// Tes ini memakai jaringan asli ke proxy (tanpa kunci -> 401 cepat),
/// persis seperti kondisi di HP Jun waktu itu.
void main() {
  testWidgets('input manual barcode tidak memunculkan FlutterError',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const NutriBuddyApp());
    await tester.pumpAndSettle();

    // Pindah ke tab Scan.
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();

    // Buka dialog Input Manual.
    await tester.tap(find.text('Input\nManual'));
    await tester.pumpAndSettle();

    // Ketik barcode Sedaap Mie Goreng.
    await tester.enterText(find.byType(TextField), '8998866200301');
    await tester.pump();

    // Tap "Cari" -> dialog input menutup, dialog loading muncul,
    // lookup jalan (401 cepat dari proxy), lalu snackbar.
    await tester.tap(find.text('Cari'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Biarkan jaringan asli selesai (di luar fake time).
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 8));
    });
    await tester.pumpAndSettle();

    final Object? error = tester.takeException();
    expect(
      error,
      isNull,
      reason: 'Ada FlutterError saat alur input manual: $error',
    );

    expect(find.textContaining('Produk tidak ditemukan'), findsOneWidget);
  });
}
