# ProGuard / R8 rules untuk NutriBuddy (dipakai build release).
# Flutter Gradle Plugin sudah membawa rule-nya sendiri untuk engine;
# di sini cuma tambahan untuk plugin yang dipakai aplikasi.

# mobile_scanner (ML Kit barcode): jangan hapus/acak API plugin-nya.
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.vision.barcode.** { *; }

# Jangan buang nama class yang dipakai refleksi oleh plugin Flutter.
-keep class io.flutter.plugins.** { *; }

# Buang log debug dari release (mengurangi info buat reverser).
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
}
