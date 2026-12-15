# NutriBuddy

Aplikasi skripsi **Kamila Nahariyati**: pemindai barcode kemasan makanan —
scan barcode, lalu lihat kandungan gizi, komposisi, dan takaran gula produknya.
Dibangun dengan Flutter, untuk **Android**.

> Status: tahap pengembangan. Fitur scan barcode sudah jalan end-to-end lewat
> rantai FatSecret → FoodBase → Open Food Facts (lihat [Cara Kerja](#cara-kerja)).

## Fitur

| Fitur | Status |
|---|---|
| Scan Barcode (kamera) → info gizi | ✅ Jalan |
| Halaman Hasil Produk: tabel nutrisi per 100 g (energi, karbohidrat, gula, lemak, lemak jenuh, protein, natrium), foto produk, merek, Data Quality Indicator | ✅ Jalan |
| Beranda: jalan pintas Mulai Scan, Foto Label, Riwayat | ✅ Jalan |
| Foto Label Gizi (OCR label kemasan) | 🚧 Segera hadir (saat ini hanya snackbar) |
| Input Manual | 🚧 Segera hadir (saat ini hanya snackbar) |
| Pilih dari Galeri | 🚧 Baru preview foto, belum diproses |
| Riwayat pemindaian | 🚧 Masih simulasi — hasil scan nyata belum disimpan |
| Nutrition Grade A–E & Nutrition Traffic Light | 🚧 Belum dibangun |

Platform: **Android saja** (belum ada folder `ios/`).

## Cara Kerja

Alur setiap scan barcode (EAN-13 / UPC):

1. **Scan** — `mobile_scanner` membaca barcode dari kamera.
2. **Jalur langsung (Premier)** — barcode dicari di FatSecret lewat
   `food/barcode/find-by-id/v2`. Endpoint ini Premier-exclusive; akun
   Basic (gratis) tidak bisa memakainya, jadi bila gagal lanjut ke langkah 3.
3. **Rantai fallback (Basic)** — FoodBase mengubah barcode jadi nama +
   merek produk → nama dicari gizinya di FatSecret (`foods/search/v5`,
   scope `basic`) → detail gizi diambil lewat `food/v5`.
4. **Fallback terakhir: Open Food Facts** — bila FatSecret tetap tidak
   menemukan produk, barcode dicari langsung di OFF v3
   (`world.openfoodfacts.org/api/v3/product/{barcode}`). OFF dipakai
   terakhir karena datanya disumbang pengguna (kualitas tidak seragam),
   tapi cakupannya produk lokal Indonesia (kode `899...`) yang FatSecret
   belum tentu punya.
5. **Pemetaan** — hasil dipetakan ke format yang sama (nama, merek,
   foto, `nutriments` per 100 g) dan ditampilkan di `ProductResultPage`.

Yang dipakai dari FoodBase **hanya nama + merek** — angka gizi tetap 100%
dari FatSecret.

Catatan pemetaan:

- FatSecret mengembalikan gizi **per sajian**, bukan per 100 g. Kode memakai
  sajian "100 g"/"100 ml" bila ada, kalau tidak dikonversi dari sajian
  bermetrik gram (`metric_serving_unit: g`, ml dianggap ≈ g).
- Natrium FatSecret dalam mg, dikonversi ke gram.
- FatSecret **tidak menyediakan komposisi bahan / alergen**, jadi
  `ingredients_text` kosong dan Data Quality Indicator maksimal 4/5.
- Open Food Facts mengembalikan gizi **langsung per 100 g** (tidak perlu
  konversi sajian) dan **menyediakan `ingredients_text`**, jadi Data
  Quality Indicator hasil OFF bisa lebih tinggi dari hasil FatSecret.

## Teknologi

- Flutter (SDK `^3.13.7`, teruji di Flutter 3.50.0 / Dart 3.14.0)
- `mobile_scanner ^7.0.0` — scan barcode dari kamera
- `image_picker ^1.2.4` — pilih foto dari galeri
- `http ^1.6.0` — panggil API
- API: [FatSecret Platform API](https://platform.fatsecret.com/) (data gizi),
  [FoodBase Barcode Lookup API](https://foodbase.dev/barcode-lookup-api/)
  (barcode → nama produk),
  [Open Food Facts API v3](https://world.openfoodfacts.org/) (fallback
  terakhir — produk lokal Indonesia)

## Struktur Proyek

```
lib/
├── main.dart                        # Shell + semua halaman (Beranda, Scan,
│                                    # Riwayat, Profil, BarcodeScannerPage)
├── services/
│   ├── fatsecret_api.dart           # OAuth2 + barcode/search/detail FatSecret,
│   │                                # pemetaan ke format halaman hasil
│   ├── foodbase_api.dart            # Resolver barcode -> nama + merek
│   └── openfoodfacts_api.dart       # Fallback terakhir: OFF v3 by barcode
└── pages/
    └── product_result_page.dart     # Halaman hasil: tabel nutrisi, foto,
                                     # Data Quality Indicator
test/
├── fatsecret_api_test.dart          # Tes pemetaan FatSecret + FoodBase
│                                    # (tanpa kredensial/jaringan)
└── openfoodfacts_api_test.dart      # Tes pemetaan OFF (tanpa jaringan)
```

## Menjalankan

### Prasyarat

- Flutter SDK (`sdk: ^3.13.7`)
- Perangkat / emulator Android
- API key (lihat bawah) — **jangan pernah di-hardcode / di-commit**

### API key yang dibutuhkan

Aplikasi **tidak** memegang kredensial FatSecret/FoodBase. Semua
panggilan ke FatSecret, FoodBase, dan Open Food Facts lewat proxy
NutriBuddy (Cloudflare Worker,
`https://nutribuddy-proxy.rohandhika.workers.dev`), yang memegang
secret provider di sisi server. Aplikasi hanya butuh satu key gerbang:

| Key | Keterangan |
|---|---|
| `PROXY_API_KEY` | Key gerbang proxy, dikirim aplikasi sebagai header `X-Proxy-Key`. Minta ke pemilik proxy; jangan pernah di-hardcode / di-commit. |

### Langkah

Salin `secrets.example.json` menjadi `secrets.json` (sudah
di-gitignore) lalu isi `PROXY_API_KEY` di dalamnya:

```bash
git clone https://github.com/kmilaasync/nutribuddy.git
cd nutribuddy
cp secrets.example.json secrets.json
# edit secrets.json, isi PROXY_API_KEY
flutter pub get
flutter run -d <id-perangkat> --dart-define-from-file=secrets.json
```

Build APK release:

```bash
flutter build apk --release --obfuscate \
  --split-debug-info=build/debug-info \
  --dart-define-from-file=secrets.json
```

Izin Android yang dipakai: `INTERNET` + `CAMERA`
(`android/app/src/main/AndroidManifest.xml`).

## Pengujian

```bash
flutter analyze
flutter test test/fatsecret_api_test.dart test/openfoodfacts_api_test.dart
```

Tes pemetaan memakai contoh respons asli dari dokumentasi FatSecret
(Colby Cheese, Cherry Coke Zero), record FoodBase (Nutella), dan hasil
cek live OFF (Teh Botol Sosro, Kopiko) — jalan tanpa kredensial dan
tanpa jaringan.

Produk yang sudah dites live:

| Barcode | Produk | Hasil |
|---|---|---|
| `3017620422003` | Nutella (Ferrero) | ✅ Ketemu |
| `0089686120714` | Indomie Mi Goreng (ekspor) | ✅ Ketemu |
| `8996006858016` | Teh Botol Sosro original | ✅ Ketemu (lewat OpenFood) |
| `8996001414002` | Kopiko / Torabika Cappuccino | ✅ Ketemu (lewat OpenFood) |

## Keterbatasan yang diketahui

- Produk lokal Indonesia (kode `899...`) belum tentu ada di katalog
  FoodBase / FatSecret — bila tidak ada di keduanya, Open Food Facts
  dipakai sebagai fallback terakhir (sudah terbukti untuk Teh Botol
  Sosro dan Kopiko di atas).
- Belum ada filter format barcode: QR / kode non-EAN ikut dikirim ke API
  dan berakhir 404.
- Belum ada `errorBuilder` kamera: izin kamera ditolak menampilkan error
  mentah dari plugin.
- Riwayat belum tersimpan — belum ada database lokal.
- Versi web: scanner butuh `zxing-wasm` dari CDN jsDelivr; aplikasi ini
  ditargetkan untuk Android.
