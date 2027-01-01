# Setup Firebase untuk Tilik

Tilik (dulu Cash+) wajib login (email/password atau Google) dan menyinkronkan transaksi ke Cloud Firestore.
Build tanpa konfigurasi Firebase sengaja hanya menampilkan layar **"Login belum dikonfigurasi"**.

Config sengaja ditaruh di `lib/firebase_config.dart`, bukan `google-services.json` + plugin
Google Services, supaya project tetap bisa di-build dan dites sebelum project Firebase ada.
Nilai di file itu bukan rahasia server (API key & App ID memang tertanam di APK).

## 1. Buat project & aplikasi Android

1. Buka <https://console.firebase.google.com>, buat project.
2. Tambahkan aplikasi Android dengan package name: `id.rapicash.rapicash`.
3. Daftarkan SHA-1 (dan SHA-256 opsional) untuk debug dan release.

Ambil SHA-1 debug dari keystore lokal:

```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

Jika memakai keystore release sendiri, jalankan `keytool` yang sama ke file keystore release.
SHA-1 bisa ditambahkan kapan saja lewat Project settings → Your apps → Add fingerprint.

## 2. Aktifkan provider Authentication

Firebase Console → **Authentication** → **Sign-in method** → aktifkan:

- **Email/Password** (tanpa email link)
- **Google** (pilih support email)

## 3. Buat Firestore & pasang Security Rules

Firebase Console → **Firestore Database** → Create database (production mode).
Lalu di tab **Rules**, pakai:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId}/transactions/{txId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    match /users/{userId}/bills/{billId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

Publish rules. Transaksi disimpan di `users/{uid}/transactions/{txId}`, daftar cicilan
di `users/{uid}/bills/doc`. **Kedua koleksi wajib ada di rules**: tanpa blok `bills`,
setiap sinkronisasi akan gagal dengan `permission-denied` ("Akses cloud ditolak").
Setiap user hanya bisa membaca/menulis dokumennya sendiri.

## 4. Isi `lib/firebase_config.dart`

Ambil nilai dari Project settings → General → Your apps → SDK setup and configuration →
**Config** (atau unduh `google-services.json` dan lihat isinya):

| Konstanta | Sumber |
|---|---|
| `apiKey` | `current_key` / `apiKey` |
| `appId` | `mobilesdk_app_id` / `appId` (format `1:...:android:...`) |
| `messagingSenderId` | `project_number` / `messagingSenderId` |
| `projectId` | `project_id` / `projectId` |
| `storageBucket` | `storage_bucket` (opsional, boleh placeholder) |
| `googleWebClientId` | Web client ID OAuth 2.0 (`client_type: 3`) |

Untuk `googleWebClientId`:

- Jika `google-services.json` sudah memuat `oauth_client` dengan `client_type: 3`, salin
  `client_id` tersebut ke `googleWebClientId`.
- Jika belum ada, buka <https://console.cloud.google.com/apis/credentials> (project yang sama),
  buat **OAuth client ID** tipe **Web application** jika belum ada, lalu salin client ID-nya.
  Google Sign-In di Android memakai ID ini sebagai `serverClientId` untuk mendapatkan `idToken`.

Nilai `PASTE_...` yang tersisa dianggap belum dikonfigurasi. Tombol Google baru aktif setelah
`googleWebClientId` terisi.

## 5. Build ulang & tes

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Install `build\app\outputs\flutter-apk\app-release.apk`, lalu tes:

1. Daftar dengan email → cek email verifikasi (best-effort) → masuk ke onboarding.
2. Tambah transaksi manual → cek dokumen muncul di Firestore `users/{uid}/transactions`.
3. Login akun sama di HP/emulator lain → transaksi ikut masuk.
4. Login Google → harus muncul pemilih akun Google.
5. Hapus transaksi di satu perangkat → setelah sinkron, transaksi hilang di perangkat lain.
6. Pengaturan → **Keluar** → cache lokal terhapus, login lagi data kembali dari cloud.

## Troubleshooting Google Sign-In

- `ApiException: 10` (DEVELOPER_ERROR): SHA-1 belum terdaftar atau package name salah.
  Tambahkan SHA-1 di Firebase Console, unduh ulang konfigurasi (jika memakai langkah OAuth
  manual, tidak perlu unduh ulang), lalu build ulang.
- `Token Google tidak didapat`: `googleWebClientId` salah/bukan tipe Web, atau SHA-1 belum cocok.
- `operation-not-allowed`: provider Email/Password atau Google belum diaktifkan.
- `permission-denied` saat sinkron: Firestore Security Rules belum dipublish sesuai langkah 3,
  atau blok `bills` belum ditambahkan (tanpa itu sinkron selalu gagal).
- `Firebase gagal diinisialisasi`: nilai `apiKey`/`appId`/`messagingSenderId`/`projectId` salah
  atau tidak cocok satu sama lain.
