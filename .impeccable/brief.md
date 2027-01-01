# Cash+ — redesign seluruh app (Neo-Brutalism)

## Scope
- Mode: Operate. Pengguna menyelesaikan tugas singkat beberapa kali sehari.
- Platform: android (Flutter). Semua layar boleh berubah; nama `Cash+` tetap; logo `C+` boleh digambar ulang.
- Target utama: `lib/ui/common.dart` (token, komponen), `lib/main.dart` (tema, `HomeShell`, navbar, FAB).
- Terkait: `lib/ui/dashboard.dart`, `review.dart`, `bills.dart`, `history.dart`, `settings.dart`, `auth.dart`, `onboarding.dart`, `transaction_edit.dart`, `splash.dart`.
- Anti-rujukan: dua tampilan sebelumnya — kartu kaca gelap (monokrom), dan "Struk Kasir" (kertas putih datar, garis putus, semuanya abu; bagian penting tidak terlihat).

## Job
- Notifikasi myBCA datang, draf muncul di Tinjau, pengguna konfirmasi dalam 1–2 tap.
- Cek total bulan ini dalam sekali lihat; nominal terbaca sebagai angka (tanda +/−), tidak pernah hanya lewat warna.
- Pantau tagihan cicilan dan tandai lunas.

## Proof
- Semua fungsi tetap: konfirmasi/edit/hapus draf, catat manual, scan struk, tambah/edit/hapus cicilan, tandai lunas, sinkronisasi, keluar akun, hapus semua data.
- Snackbar sukses tetap hijau `#2FBF71` di atas layar.

## Constraints
- Material 3 untuk struktur, navigasi, dan interaksi (NavigationBar, FAB, dialog, snackbar, tombol).
- Touch target ≥ 48dp. Kontras teks ≥ 4.5:1. Dark theme wajib ada dan dirancang, bukan inversi cepat.
- `flutter test` 49 tes harus lulus; label teks yang diuji tidak boleh berubah.
- Digunakan beberapa kali sehari, singkat, di dalam dan luar ruangan siang hari.

## Direction contract
### THESIS
- Uang yang keluar harus menonjol, bukan membaur. Cash+ adalah papan pengumuman keuangan: blok warna solid dengan garis hitam tebal dan bayangan offset keras, di mana setiap nominal adalah judul dan setiap keputusan adalah tombol besar. Yang ditolak: halaman putih rata yang semuanya sama penting, dan kartu kaca yang menyembunyikan angka.

### OWN-WORLD
- Palet: latar krem `#F5F0E6`, garis/tinta hitam `#111111`, kuning aksen `#FFD23F` untuk aksi utama dan halaman aktif, merah `#E5484D` untuk pengeluaran dan aksi hapus, hijau `#2FBF71` untuk pemasukan dan sukses, biru `#4C8DFF` untuk draf yang menunggu.
- Bentuk: sudut siku; garis luar hitam 3; bayangan offset solid 5,5 hitam tanpa blur; tidak ada gradien, tidak ada blur, tidak ada transparansi kaca.
- Tipografi: judul nominal besar (36–44) dan tebal 800, label huruf besar berjarak, isi 15.
- Signature move: setiap angka penting dicetak di dalam blok kuning atau merah bergaris hitam, sehingga total dan draf langsung terlihat dari seberang ruangan.

### STORY
- Pengguna membuka Cash+ dan langsung melihat blok kuning besar berisi total pengeluaran bulan ini; di bawahnya draf menunggu di blok biru dengan tombol "Konfirmasi" hitam; mengenali pengeluaran dari tanda minus dan blok merah, pemasukan dari tanda plus dan blok hijau; mengetuk satu tombol besar untuk selesai.

### FIRST VIEWPORT
- Latar krem penuh. Baris atas: wordmark `Cash+` di blok hitam (teks krem) + tanggal di sebelahnya.
- Blok kuning bergaris hitam dengan bayangan offset: label "Total Pengeluaran Bulan Ini", angka Rp 36–40 tebal, baris kecil "Hari ini · N transaksi".
- Blok biru bergaris hitam: "N transaksi perlu dikonfirmasi" + tombol hitam "Tinjau" (bila ada draf).
- Daftar transaksi: tiap baris bergaris hitam bawah, nominal rata kanan tebal; pengeluaran merah dengan −, pemasukan hijau dengan +.
- Tab bar hitam bawah dengan tab aktif berupa blok kuning; FAB kuning bergaris hitam "Catat" di kanan bawah.

### FORM
- seed: none (pinned). Pengguna mem-pin dunia dan pengalaman layar pertama dengan kata-kata: "coba terapkan design neo-brutalism" dan "c" (sangat khas dan berani, meski terlihat tidak seperti aplikasi bank sama sekali), untuk masalah "terlalu datar, terlalu bosan, dan terlalu sulit membedakan bagian penting". Roll `concept-seed` sudah dijalankan (seed:4b3ae6701df84877) dan digantikan oleh pin pengguna.

### FINISH
- "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"
