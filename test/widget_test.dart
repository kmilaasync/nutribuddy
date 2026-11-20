import 'package:flutter_test/flutter_test.dart';
import 'package:nutribuddy/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('aplikasi terbuka di Beranda', (tester) async {
    // Riwayat kosong di awal tes (mock SharedPreferences).
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const NutriBuddyApp());
    // Beberapa frame: satu untuk membangun, sisanya untuk
    // FutureBuilder riwayat (SharedPreferences mock) yang selesai.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('NutriBuddy'), findsWidgets);
    expect(find.text('Analisis terakhir'), findsOneWidget);
    expect(find.textContaining('Belum ada analisis.'), findsOneWidget);
  });
}
