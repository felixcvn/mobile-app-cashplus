# Cash+ (RapiCash) MVP

Pemantauan cash flow pribadi dari notifikasi myBCA. Android-only (Flutter + native Kotlin).

## Fitur MVP

- Login wajib dengan Firebase Authentication: email/password (daftar, masuk, lupa password, verifikasi email) dan Google Sign-In.
- Sinkronisasi cloud ke Cloud Firestore per akun (`users/{uid}/transactions/{txId}`), merge last-write-wins + tombstone agar hapus/edit tidak resurrection; data ikut saat pindah perangkat.
- Onboarding + penjelasan privasi sebelum meminta akses notifikasi.
- `NotificationListenerService` dengan allow-list package:
  - `com.bca.mybca.omni.android` (utama)
  - `com.google.android.gm`, `com.microsoft.office.outlook` (preview email BCA, selalu perlu tinjauan)
- Parser nominal `IDR 20,000.00`, `Rp20.000`, `Rp 20.000,00`; tipe expense/income; kategori myBCA dipetakan + `sourceCategory` disimpan.
- Deduplikasi fingerprint 60 detik, cap 200 draf, `dismissed` disimpan 30 hari (draf kedaluwarsa ikut dibersihkan dari cloud).
- Draf: konfirmasi / edit / hapus. Ledger + transaksi manual.
- Dashboard: hari ini, bulan ini, rentang kustom, kategori teratas, tren 7 hari, badge draf.
- Riwayat: pencarian + filter periode.
- Pengaturan: status akun, status sinkronisasi, tombol Sinkronkan, Keluar, dan Hapus semua data akun (cloud + lokal).
- Penyimpanan lokal terenkripsi (`EncryptedSharedPreferences` + Android Keystore). Isi/judul notifikasi mentah tidak pernah disimpan, dikirim ke cloud, atau dilog.

## Konfigurasi Firebase

Login dan sync membutuhkan project Firebase. Ikuti langkah lengkap di [FIREBASE_SETUP.md](FIREBASE_SETUP.md):
buat project + aplikasi Android `id.rapicash.rapicash`, daftarkan SHA-1, aktifkan Email/Password +
Google, publish Firestore rules, lalu isi `lib/firebase_config.dart`.

Sampai konfigurasi diisi, APK yang di-build akan berhenti di layar "Login belum dikonfigurasi".

## Struktur

```
lib/
  main.dart            # bootstrap auth+repo+sync, app shell, lifecycle refresh
  firebase_config.dart # konstanta konfigurasi Firebase (isi dari console)
  auth.dart            # FirebaseAuthApi + AuthController
  sync.dart            # planSync LWW, FirestoreBackend, SyncController
  models.dart          # Transaction, kategori, format Rupiah/tanggal, agregasi
  native.dart          # MethodChannel bridge + AppRepository
  ui/                  # auth, onboarding, dashboard, review, edit, history, settings
android/app/src/main/kotlin/id/rapicash/rapicash/
  MainActivity.kt      # MethodChannel, status izin, debug intent hook
  RapiCashListenerService.kt
  Ingestor.kt          # satu jalur parse → dedupe → simpan
  TransactionParser.kt # parser murni Kotlin
  Transaction.kt       # model + fingerprint SHA-256
  TransactionStore.kt  # encrypted store, tombstone, owner akun
```

## Build & test

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug        # atau --release

cd android
.\gradlew.bat testDebugUnitTest  # unit test parser Kotlin
```

## Uji manual di emulator/perangkat

```powershell
adb install -r build\app\outputs\flutter-apk\app-debug.apk
adb shell cmd notification allow_listener id.rapicash.rapicash/id.rapicash.rapicash.RapiCashListenerService
adb shell am start -n id.rapicash.rapicash/.MainActivity
```

Build debug punya jalur injeksi (tidak aktif di release) untuk menguji jalur ingest asli:

```powershell
adb shell "am start -n id.rapicash.rapicash/.MainActivity --es debugText 'Pengeluaran sebesar IDR 20,000.00 di kategori Pengeluaran Bisnis.'"
```

## Batasan MVP (sengaja ditunda)

- Tanpa kategori kustom UI, ekspor CSV, budget, dan analytics SDK.
- Deduplikasi memakai satu bucket 60 detik sesuai PRD; bukan rekonsiliasi mutasi.
- Timestamp sync memakai jam perangkat (last-write-wins), bukan server timestamp.
- Aplikasi tidak terhubung ke BCA dan tidak menyimpan kredensial bank apa pun.
