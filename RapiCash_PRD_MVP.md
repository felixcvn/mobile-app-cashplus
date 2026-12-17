# Product Requirements Document

## RapiCash — Pemantauan Cash Flow Pribadi dari Notifikasi myBCA

| Field | Nilai |
| --- | --- |
| Versi | 1.0 — MVP |
| Status | Siap untuk pengembangan |
| Platform awal | Android (Flutter + native Kotlin) |
| Pemilik produk | Product & Engineering |
| Target rilis MVP | 8–10 minggu setelah kickoff |

## 1. Ringkasan produk

RapiCash adalah aplikasi Android untuk membantu pengguna memahami arus kas pribadi tanpa mencatat transaksi satu per satu. Aplikasi membaca notifikasi transaksi dari aplikasi myBCA di perangkat pengguna, mengekstrak nominal dan kategori, lalu menampilkan transaksi tersebut untuk ditinjau sebelum masuk ke catatan cash flow.

MVP memprioritaskan sumber notifikasi langsung myBCA. Preview email BCA dari Gmail/Outlook dapat didukung sebagai sumber sekunder, tetapi bukan sumber utama karena preview email tidak menyertakan header pengirim lengkap dan kontennya bisa dipotong.

RapiCash bukan aplikasi perbankan, tidak terhubung ke rekening BCA, dan tidak meminta maupun menyimpan kredensial bank, PIN, OTP, CVV, atau nomor kartu lengkap.

## 2. Masalah yang diselesaikan

Pengguna aktif bertransaksi, tetapi kesulitan menjaga catatan pengeluaran karena proses pencatatan manual memerlukan disiplin tinggi. Notifikasi myBCA sudah memberi sinyal transaksi secara cepat, namun data tersebut tidak otomatis menjadi ringkasan cash flow yang mudah dibaca.

RapiCash mengubah notifikasi tersebut menjadi draf transaksi. Pengguna tetap memegang kendali melalui proses peninjauan dan konfirmasi, sehingga aplikasi tidak mencatat transaksi salah secara otomatis.

## 3. Sasaran dan indikator keberhasilan

### Sasaran produk

1. Membuat transaksi pengeluaran dari notifikasi myBCA dapat masuk ke daftar tinjauan dalam waktu maksimal 10 detik setelah notifikasi diterima sistem Android.
2. Mengurangi pencatatan transaksi manual harian.
3. Memberi ringkasan pengeluaran berdasarkan kategori dan periode.
4. Menjaga data finansial tetap berada di perangkat pada MVP.

### Metrik keberhasilan MVP

| Metrik | Target awal |
| --- | --- |
| Aktivasi akses notifikasi setelah onboarding | ≥ 60% pengguna yang menyelesaikan onboarding |
| Keberhasilan parsing nominal myBCA | ≥ 98% pada kumpulan uji notifikasi yang disetujui |
| Transaksi yang dikonfirmasi pengguna | ≥ 70% dari transaksi terdeteksi |
| Waktu dari notifikasi ke draf transaksi | p95 ≤ 10 detik |
| Crash-free session | ≥ 99,5% |
| Raw notification yang tersimpan | 0 |

## 4. Pengguna sasaran

### Persona utama — Profesional muda aktif bertransaksi

- Memakai myBCA sebagai aplikasi utama untuk pembayaran, transfer, dan QRIS.
- Ingin tahu total pengeluaran tanpa membuat spreadsheet setiap hari.
- Mau mengoreksi kategori yang keliru, tetapi tidak ingin input nominal berulang kali.
- Sangat sensitif terhadap privasi data bank.

### Persona sekunder — Pemilik usaha kecil

- Memisahkan transaksi pribadi dan bisnis secara sederhana.
- Membutuhkan ringkasan cepat pengeluaran bisnis.
- Memanfaatkan kategori seperti pada notifikasi contoh: `Pengeluaran Bisnis`.

## 5. Ruang lingkup

### Termasuk dalam MVP

- Aplikasi Android berbasis Flutter.
- Onboarding dan penjelasan izin akses notifikasi.
- Pembacaan notifikasi dari package myBCA: `com.bca.mybca.omni.android`.
- Parsing nominal, tipe transaksi, waktu terima, dan kategori yang tersedia dalam notifikasi.
- Daftar transaksi yang perlu ditinjau.
- Konfirmasi, edit, hapus, dan kategorisasi transaksi.
- Dashboard pengeluaran harian/bulanan dan total per kategori.
- Penyimpanan lokal terenkripsi.
- Pencegahan duplikasi transaksi dasar.
- Dukungan sumber sekunder Gmail/Outlook yang dibatasi dan selalu memerlukan tinjauan.

### Tidak termasuk dalam MVP

- Login atau koneksi langsung ke akun/perbankan BCA.
- Transfer uang, pembayaran, top-up, atau tindakan finansial apa pun.
- Pembacaan SMS, WhatsApp, atau data aplikasi lain.
- Sinkronisasi cloud atau berbagi data antarperangkat.
- iOS. iOS tidak menyediakan mekanisme umum yang setara untuk membaca notifikasi aplikasi lain.
- Rekonsiliasi dengan mutasi rekening resmi.
- Deteksi fraud atau rekomendasi investasi.

## 6. Alur pengguna

### 6.1 Onboarding

1. Pengguna membuka RapiCash untuk pertama kali.
2. Aplikasi menjelaskan bahwa akses notifikasi diperlukan untuk mendeteksi transaksi myBCA, hanya memproses sumber yang diizinkan, dan tidak menyimpan isi notifikasi mentah.
3. Pengguna memilih **Aktifkan notifikasi myBCA**.
4. Aplikasi membuka halaman akses notifikasi Android.
5. Pengguna mengaktifkan akses untuk RapiCash dan kembali ke aplikasi.
6. Aplikasi menampilkan status **Akses aktif** dan menjelaskan bahwa transaksi berikutnya akan muncul sebagai draf untuk dikonfirmasi.

### 6.2 Tangkapan transaksi myBCA

Contoh notifikasi:

> Catatan Finansial — Pengeluaran sebesar IDR 20,000.00 di kategori Pengeluaran Bisnis.

1. Android meneruskan notifikasi dari package myBCA ke `NotificationListenerService` RapiCash.
2. Service memverifikasi package sumber dan memastikan ada pola transaksi yang didukung.
3. Parser menghasilkan draf berikut:

| Field | Hasil |
| --- | --- |
| Tipe | Pengeluaran |
| Nominal | Rp20.000 |
| Kategori awal | Pengeluaran Bisnis |
| Merchant | Tidak tersedia / kosong |
| Status | Perlu ditinjau |
| Sumber | Notifikasi myBCA |

4. Service segera membuang judul dan isi notifikasi mentah; hanya field terstruktur disimpan.
5. Saat pengguna membuka aplikasi, draf tampil pada daftar **Perlu dikonfirmasi**.
6. Pengguna dapat mengonfirmasi, mengubah kategori/merchant/nominal, atau menghapus draf.

### 6.3 Review transaksi

Pada setiap kartu transaksi, pengguna dapat:

- Menekan **Konfirmasi** untuk mencatat transaksi.
- Menekan **Edit** untuk mengubah nominal, kategori, merchant, dan tanggal.
- Menekan **Bukan transaksi saya / Hapus** untuk membuang draf tanpa mencatatnya.
- Menekan **Selalu gunakan kategori ini** untuk menyimpan aturan kategori lokal pada fase lanjutan.

## 7. Persyaratan fungsional

### FR-01 — Konfigurasi akses notifikasi

- Aplikasi harus mengecek status akses notifikasi setiap kali dibuka dan saat kembali dari halaman Settings.
- Jika akses tidak aktif, aplikasi harus menjelaskan dampaknya dan menyediakan tombol menuju `Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS`.
- Aplikasi tidak boleh mencoba mengaktifkan izin tanpa tindakan pengguna.

### FR-02 — Filter sumber notifikasi

- Sumber utama harus persis package myBCA `com.bca.mybca.omni.android`.
- Sumber sekunder yang diizinkan: Gmail (`com.google.android.gm`) dan Outlook (`com.microsoft.office.outlook`), dengan filter kata BCA dan status selalu perlu ditinjau.
- Notifikasi dari package lain harus diabaikan tanpa dibaca, disimpan, atau dikirim ke analitik.
- Jika package myBCA berubah, daftar sumber tepercaya harus dapat diperbarui lewat rilis aplikasi; tidak boleh mengubah filter secara diam-diam dari server pada MVP.

### FR-03 — Parsing transaksi

- Parser harus mendukung nominal berformat `IDR 20,000.00`, `Rp20.000`, `Rp 20.000,00`, dan variasi spasi yang wajar.
- Parser harus menghapus dua digit pecahan pada nominal Rupiah: `IDR 20,000.00` menjadi `20000`, bukan `2000000`.
- Parser harus mendeteksi kata pengeluaran sebagai `expense` dan kata pemasukan/kredit/dana masuk sebagai `income`.
- Parser harus mengambil kategori dari pola `di kategori <nama kategori>` jika tersedia.
- Merchant boleh kosong; jangan mengarang merchant dari kategori.
- Setiap hasil parser harus memiliki nilai confidence 0–1 dan status `needsReview = true` pada MVP.
- Jika nominal tidak dapat diparse dengan aman, transaksi tidak boleh dibuat.

### FR-04 — Pencegahan duplikasi

- Aplikasi membuat fingerprint dari nominal, tipe, kategori, sumber, dan bucket waktu penerimaan.
- Notifikasi identik dalam bucket 60 detik hanya menghasilkan satu draf.
- Pengguna tetap dapat membuat transaksi manual yang memiliki nominal sama.
- Logika deduplikasi tidak boleh menggunakan isi notifikasi mentah setelah parsing selesai.

### FR-05 — Manajemen transaksi

- Pengguna dapat melihat daftar draf transaksi, diurutkan dari terbaru.
- Pengguna dapat mengonfirmasi, mengedit, dan menghapus transaksi.
- Transaksi yang dikonfirmasi masuk ke ledger lokal.
- Transaksi yang dihapus dicatat sebagai status `dismissed` secara lokal selama maksimal 30 hari untuk mencegah muncul kembali, lalu dapat dibersihkan otomatis.
- Pengguna dapat menambah transaksi manual.

### FR-06 — Dashboard

- Dashboard menampilkan total pengeluaran hari ini, bulan berjalan, dan kategori pengeluaran terbesar.
- Dashboard menampilkan jumlah transaksi yang perlu ditinjau.
- Pengguna dapat memilih rentang: hari ini, 7 hari, bulan berjalan, dan rentang kustom.
- Nilai dashboard hanya menghitung transaksi berstatus `confirmed` secara default; jumlah draf ditampilkan terpisah.

### FR-07 — Kategori

Kategori awal: Makan & Minum, Transportasi, Belanja, Tagihan, Kesehatan, Hiburan, Pendidikan, Bisnis, Transfer, Lainnya.

- Kategori dari myBCA boleh dipetakan ke kategori RapiCash, tetapi nilai sumber harus disimpan sebagai `sourceCategory` agar dapat diaudit pengguna.
- Pengguna dapat membuat kategori sendiri pada MVP jika biaya implementasi rendah; bila tidak, masuk fase 1.1.

## 8. Persyaratan nonfungsional

### Keamanan dan privasi

- Pemrosesan parsing berlangsung di perangkat.
- Isi/judul notifikasi mentah tidak boleh disimpan di disk, dikirim ke server, atau dicatat di log produksi.
- Data transaksi terstruktur disimpan menggunakan penyimpanan terenkripsi Android (`EncryptedSharedPreferences` atau database terenkripsi setara); kunci dikelola Android Keystore.
- Aplikasi tidak memiliki field atau flow untuk password, PIN, OTP, CVV, nomor kartu penuh, atau user ID bank.
- App harus menawarkan penghapusan semua data lokal di Settings.
- App harus menampilkan kebijakan privasi sebelum meminta izin notifikasi.
- Akses notifikasi harus dibatasi dalam kode ke daftar package tepercaya. Walaupun Android memberikan izin yang luas, RapiCash tidak boleh memproses sumber lain.

### Performa dan reliabilitas

- Proses parser untuk satu notifikasi harus selesai < 100 ms pada perangkat kelas menengah.
- Service tidak boleh menjalankan network request saat menangani notifikasi.
- Maksimum 200 draf belum ditinjau disimpan; setelah itu draf tertua dapat diarsipkan atau meminta pengguna meninjau.
- Aplikasi harus tetap dapat menampilkan ledger saat perangkat offline.

### Aksesibilitas

- Semua aksi transaksi memiliki label pembaca layar.
- Rasio kontras mengikuti WCAG AA sedapat mungkin.
- Nilai nominal tidak hanya dibedakan melalui warna.

## 9. Arsitektur teknis

```text
myBCA notification
        ↓
Android NotificationListenerService (Kotlin)
        ↓  filter package + parser + deduplikasi
Encrypted local store (structured records only)
        ↓ MethodChannel
Flutter UI (review, ledger, dashboard)
```

### Komponen

| Komponen | Tanggung jawab |
| --- | --- |
| Flutter UI | Onboarding, dashboard, review, edit transaksi, Settings |
| Native Kotlin service | Menerima notifikasi Android secara background dan melakukan parsing awal |
| Parser | Konversi format nominal, tipe, kategori, confidence |
| Encrypted local store | Menyimpan draf dan ledger lokal tanpa raw notification |
| MethodChannel | Membaca status izin dan data transaksi antara Flutter dan Android |

### Model data minimum

| Field | Tipe | Keterangan |
| --- | --- | --- |
| id | UUID | Identitas transaksi |
| amount | integer | Rupiah tanpa pecahan |
| type | enum | `expense` atau `income` |
| category | string | Kategori RapiCash / hasil parser |
| sourceCategory | string nullable | Kategori asli myBCA |
| merchant | string nullable | Kosong jika tak tersedia |
| occurredAt | datetime | Waktu notifikasi atau waktu yang diedit user |
| source | enum | `mybca_notification`, `email_preview`, `manual` |
| status | enum | `pending_review`, `confirmed`, `dismissed` |
| confidence | decimal | 0.00–1.00 |
| fingerprint | hash | Pencegahan duplikasi |
| createdAt | datetime | Waktu draf dibuat |
| updatedAt | datetime | Waktu perubahan terakhir |

## 10. Desain layar MVP

1. **Onboarding & Privasi** — nilai produk, batasan, izin notifikasi.
2. **Dashboard** — total pengeluaran, tren ringkas, kategori teratas, badge draf.
3. **Perlu dikonfirmasi** — daftar draf dengan aksi Konfirmasi, Edit, Hapus.
4. **Edit transaksi** — nominal, tipe, kategori, merchant, waktu.
5. **Riwayat** — transaksi terkonfirmasi dan pencarian/filter periode.
6. **Settings** — status permission, sumber yang diizinkan, ekspor data (fase berikutnya), hapus data lokal, kebijakan privasi.

## 11. Analitik produk

Analitik hanya boleh mengirim event agregat atau pseudonim yang tidak memuat nominal, merchant, kategori mentah, isi notifikasi, atau identitas bank.

| Event | Properti aman |
| --- | --- |
| `onboarding_completed` | version |
| `notification_access_enabled` | source_count |
| `notification_parsed` | source, parse_result, confidence_bucket |
| `transaction_reviewed` | action: confirm/edit/dismiss |
| `dashboard_viewed` | range |
| `local_data_deleted` | none |

## 12. Rencana pengembangan

### Sprint 0 — Fondasi (minggu 1)

- Finalisasi desain UX dan privacy notice.
- Menyiapkan Flutter project, CI, linting, dan test harness.
- Menentukan kumpulan data uji yang disamarkan dari berbagai format notifikasi.

### Sprint 1 — Tangkapan dan parser (minggu 2–3)

- `NotificationListenerService` dan pengecekan izin.
- Filter package myBCA.
- Parser nominal dan kategori, termasuk format `IDR 20,000.00`.
- Encrypted local store dan deduplikasi.
- Unit test parser dan test perangkat fisik.

### Sprint 2 — Produk inti (minggu 4–5)

- Onboarding, daftar review, konfirmasi/edit/hapus.
- Ledger dan kategori dasar.
- Dashboard periode hari/bulan.
- Penghapusan data lokal.

### Sprint 3 — Hardening (minggu 6–7)

- Uji regresi parser dan variasi locale.
- Uji permission revoke, reboot perangkat, dan notifikasi burst.
- Aksesibilitas, error states, dan crash reporting tanpa data finansial.
- Internal beta dengan 10–30 pengguna.

### Sprint 4 — Rilis MVP (minggu 8–10)

- Perbaikan berdasarkan beta.
- Privacy policy, halaman store, dan disclosure permission.
- Uji rilis pada Android versi yang didukung.
- Staged rollout dan monitoring metrik.

## 13. Kriteria penerimaan rilis

### Notifikasi myBCA

- [ ] Notifikasi dari `com.bca.mybca.omni.android` yang berisi `Pengeluaran sebesar IDR 20,000.00 di kategori Pengeluaran Bisnis` menghasilkan draf pengeluaran Rp20.000, kategori Pengeluaran Bisnis.
- [ ] Notifikasi yang tidak memiliki nominal tidak membuat draf.
- [ ] Notifikasi dari aplikasi selain sumber tepercaya tidak diproses.
- [ ] Notifikasi identik dua kali dalam 60 detik menghasilkan satu draf.
- [ ] Isi notifikasi mentah tidak ditemukan dalam storage aplikasi atau log rilis.

### Pengalaman pengguna

- [ ] Pengguna dapat mengaktifkan dan mencabut akses notifikasi tanpa crash.
- [ ] Pengguna dapat mengonfirmasi, mengedit, dan menghapus draf.
- [ ] Dashboard tidak menghitung draf sebagai transaksi terkonfirmasi.
- [ ] Nominal yang ditampilkan menggunakan format Rupiah.
- [ ] Semua fungsi inti dapat digunakan offline setelah aplikasi terpasang.

### Keamanan

- [ ] Tidak ada input maupun storage untuk kredensial bank.
- [ ] Data terstruktur lokal terenkripsi.
- [ ] Fitur hapus semua data menghapus draf, ledger, kategori kustom, dan aturan lokal.
- [ ] Privacy notice menjelaskan scope dan cara mencabut akses notifikasi.

## 14. Risiko dan mitigasi

| Risiko | Dampak | Mitigasi |
| --- | --- | --- |
| Format notifikasi myBCA berubah | Parser gagal | Parser berbasis test fixture, versioning rule, rilis update cepat |
| Notifikasi hanya punya kategori, tanpa merchant | Insight terbatas | Simpan merchant kosong; beri edit manual; jangan mengarang nilai |
| User mengira aplikasi terhubung ke BCA | Risiko kepercayaan | Bahasa produk yang jelas: baca notifikasi, bukan akses rekening |
| Izin notifikasi terasa invasif | Aktivasi rendah | Disclosure eksplisit, filter package lokal, tanpa upload raw data |
| False positive dari preview email | Catatan salah | Email selalu `pending_review`; myBCA jadi sumber utama |
| OS/vendor membatasi listener | Transaksi terlambat | Tampilkan status diagnostik dan panduan baterai/permission sesuai perangkat |

## 15. Keputusan terbuka

1. Apakah ledger dan draf memakai satu database terenkripsi (direkomendasikan) atau encrypted preferences pada prototipe awal?
2. Apakah kategori `Pengeluaran Bisnis` dipertahankan mentah atau dimapping otomatis menjadi `Bisnis` sambil menyimpan nilai sumber?
3. Berapa lama transaksi berstatus `dismissed` disimpan sebelum dibersihkan?
4. Apakah ekspor CSV lokal masuk versi 1.1 atau rilis MVP?
5. Apakah app memakai kunci aplikasi/biometrik saat dibuka pada versi 1.1?

## 16. Fase pasca-MVP

- Aturan kategorisasi lokal berdasarkan pola merchant yang dikonfirmasi pengguna.
- Budget bulanan dan peringatan limit kategori.
- Ekspor CSV terenkripsi atau berbasis share sheet.
- Backup/sinkronisasi opt-in dengan end-to-end encryption.
- Integrasi Gmail OAuth yang memverifikasi alamat pengirim, jika kebutuhan email tetap kuat.
- Dukungan bank lain melalui parser yang terpisah dan consent per sumber.
