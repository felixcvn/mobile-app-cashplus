import 'package:flutter/material.dart';

import '../auth.dart';
import '../models.dart';
import '../native.dart';
import '../sync.dart';
import 'common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.repo,
    required this.auth,
    required this.sync,
  });

  final AppRepository repo;
  final AuthController auth;
  final SyncController sync;

  Future<void> _syncNow(BuildContext context) async {
    await sync.syncNow();
    if (!context.mounted) return;
    final failed = sync.status == SyncStatus.failed;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed
              ? (sync.error ?? 'Sinkronisasi gagal.')
              : 'Sinkronisasi selesai.',
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    // Push anything pending first so switching accounts does not lose edits.
    await sync.syncNow();
    if (!context.mounted) return;
    final failed = sync.status == SyncStatus.failed;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(failed ? 'Keluar tanpa sinkron?' : 'Keluar dari akun?'),
        content: Text(
          failed
              ? 'Sinkronisasi terakhir gagal. Perubahan yang belum tersinkron di perangkat ini '
                    'akan hilang jika kamu keluar sekarang. Data yang sudah tersimpan di cloud tetap aman.\n\n'
                    'Tetap keluar?'
              : 'Data transaksi tetap tersimpan di akunmu dan bisa diambil lagi saat masuk di '
                    'perangkat ini maupun perangkat lain. Cache lokal yang terenkripsi di perangkat '
                    'ini akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: failed ? kDanger : kInk,
              foregroundColor: kPaper,
              side: const BorderSide(color: kInk, width: 2),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await sync.clearLocalForSignOut();
      await auth.signOut();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal keluar: $e')));
    }
  }

  Future<void> _deleteAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus semua data akun?'),
        content: const Text(
          'Draf, riwayat transaksi, dan cadangan cloud untuk akun ini akan dihapus permanen. '
          'Kamu tetap masuk, tetapi data tidak bisa dikembalikan lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kDanger,
              foregroundColor: kPaper,
              side: const BorderSide(color: kInk, width: 2),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus semua'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await sync.deleteAllData();
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Semua data akun dihapus.')));
    } on SyncFailure catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal menghapus data. Periksa koneksi internet.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = auth.user;
    final rawName = user?.displayName?.trim() ?? '';
    final email = user?.email?.trim() ?? '';
    final name = rawName.isNotEmpty ? rawName : 'Akun Cash+';
    final initialSource = rawName.isNotEmpty ? rawName : email;
    final initial = initialSource.isEmpty
        ? '?'
        : initialSource[0].toUpperCase();
    final syncing = sync.status == SyncStatus.syncing;
    final enabled = repo.enabled;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        const ReceiptHead(
          title: 'Pengaturan',
          sub: 'Akun, akses notifikasi, dan data',
        ),
        const SectionLabel('Akun', padTop: false),
        Block(
          color: paper(context),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AccountLine(
                name: name,
                email: email,
                initial: initial,
                isGoogle: user?.isGoogle == true,
              ),
              const SizedBox(height: 14),
              ReceiptRule(padding: EdgeInsets.zero),
              const SizedBox(height: 12),
              Text(
                _syncTitle(sync),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: groundText(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _syncSubtitle(sync),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: muted(context),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: syncing ? null : () => _syncNow(context),
                      icon: const Icon(Icons.sync_rounded, size: 17),
                      label: Text(syncing ? 'Menyinkronkan...' : 'Sinkronkan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _signOut(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: kDangerDeep,
                        foregroundColor: kPaper,
                        side: const BorderSide(color: kInk, width: 2),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: const Text(
                        'Keluar',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SectionLabel('Tampilan'),
        Block(
          color: paper(context),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'light', label: Text('Terang')),
                  ButtonSegment(value: 'dark', label: Text('Gelap')),
                  ButtonSegment(value: 'system', label: Text('Sistem')),
                ],
                selected: {repo.themeMode},
                showSelectedIcon: false,
                onSelectionChanged: (s) => repo.setThemeMode(s.first),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
                  side: WidgetStatePropertyAll(
                    BorderSide(color: outline(context), width: 2),
                  ),
                  backgroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? outline(context)
                        : paper(context),
                  ),
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (s) => s.contains(WidgetState.selected)
                        ? paper(context)
                        : groundText(context),
                  ),
                  textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sistem mengikuti pengaturan terang/gelap HP.',
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: muted(context),
                ),
              ),
            ],
          ),
        ),
        const SectionLabel('Akses notifikasi'),
        Block(
          color: enabled ? kIncome : kHighlight,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      enabled
                          ? 'Akses notifikasi aktif'
                          : 'Akses notifikasi belum aktif',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: kInk,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: const BoxDecoration(color: kInk),
                    child: Text(
                      enabled ? 'AKTIF' : 'OFF',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: kHighlight,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                enabled
                    ? 'Cash+ memantau hanya sumber yang diizinkan. Draf baru muncul otomatis.'
                    : 'Tanpa akses ini, transaksi myBCA tidak bisa dideteksi otomatis. '
                          'Kamu masih bisa mencatat manual.',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: kInk,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: repo.openNotificationSettings,
                style: OutlinedButton.styleFrom(
                  backgroundColor: kPaper,
                  foregroundColor: kInk,
                  side: const BorderSide(color: kInk, width: 2),
                ),
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text(
                  'Buka pengaturan notifikasi',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        const SectionLabel('Sumber yang dipantau'),
        Block(
          color: paper(context),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Column(
            children: [
              const _SourceRow(
                title: 'Notifikasi myBCA',
                subtitle: 'com.bca.mybca.omni.android · sumber utama',
                icon: Icons.account_balance_wallet_outlined,
              ),
              ReceiptRule(padding: EdgeInsets.zero),
              const _SourceRow(
                title: 'Gmail',
                subtitle:
                    'com.google.android.gm · preview email BCA, selalu perlu tinjauan',
                icon: Icons.mail_outline,
              ),
              ReceiptRule(padding: EdgeInsets.zero),
              const _SourceRow(
                title: 'Outlook',
                subtitle:
                    'com.microsoft.office.outlook · preview email BCA, selalu perlu tinjauan',
                icon: Icons.alternate_email,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text(
            'Notifikasi dari aplikasi lain diabaikan tanpa dibaca. Isi/judul notifikasi mentah '
            'tidak disimpan di disk, tidak dikirim ke server, dan tidak masuk log produksi.',
            style: TextStyle(fontSize: 11, height: 1.45, color: muted(context)),
          ),
        ),
        const SectionLabel('Privasi & data'),
        Block(
          color: paper(context),
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ReceiptLine(
                label: 'Kebijakan privasi',
                sub: 'Cara Cash+ memproses, menyimpan, dan menyinkronkan data',
                amount: '›',
                negative: false,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                ),
              ),
              ReceiptLine(
                label: 'Hapus semua data akun',
                sub: 'Draf, riwayat, dan cadangan cloud akun ini',
                amount: '',
                negative: false,
                labelColor: kDanger,
                onTap: () => _deleteAll(context),
              ),
            ],
          ),
        ),
        const SectionLabel('Tentang'),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
          child: Text(
            'Cash+ 1.0 · Pemantauan cash flow pribadi dari notifikasi myBCA dengan akun dan '
            'sinkronisasi cloud. Aplikasi ini tidak terhubung ke rekening BCA dan tidak meminta '
            'kredensial bank.',
            style: TextStyle(fontSize: 12, height: 1.45, color: muted(context)),
          ),
        ),
        const ReceiptFoot('DATA TERSIMPAN DI PERANGKAT INI'),
      ],
    );
  }
}

String _syncTitle(SyncController sync) => switch (sync.status) {
  SyncStatus.syncing => 'Menyinkronkan...',
  SyncStatus.synced => 'Tersinkron',
  SyncStatus.failed => 'Sinkronisasi gagal',
  SyncStatus.idle => 'Siap sinkronisasi',
};

String _syncSubtitle(SyncController sync) {
  if (sync.status == SyncStatus.failed) {
    return sync.error ?? 'Periksa koneksi internet lalu coba lagi.';
  }
  if (sync.status == SyncStatus.syncing) {
    return 'Mengambil dan mengirim perubahan transaksi...';
  }
  final at = sync.lastSyncedAt;
  if (at != null) {
    return 'Terakhir ${formatDate(at)} pukul ${formatTime(at)}. Data mengikuti akun di perangkat lain.';
  }
  return 'Data transaksi tersimpan lokal dan disinkronkan ke akunmu.';
}

/// Account row: name, email and sign-in method as separate lines so each is
/// its own text node (screen readers and tests can target them).
class _AccountLine extends StatelessWidget {
  const _AccountLine({
    required this.name,
    required this.email,
    required this.initial,
    required this.isGoogle,
  });

  final String name;
  final String email;
  final String initial;
  final bool isGoogle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: blockDecoration(kHighlight, context),
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: kInk,
          ),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                height: 1.25,
                color: groundText(context),
              ),
            ),
            if (email.isNotEmpty)
              Text(
                email,
                style: TextStyle(
                  fontSize: 11.5,
                  color: muted(context),
                  height: 1.3,
                ),
              ),
            Text(
              isGoogle ? 'Masuk dengan Google' : 'Masuk dengan email',
              style: TextStyle(
                fontSize: 11.5,
                color: muted(context),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Icon(icon, size: 20, color: groundText(context)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: groundText(context),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: muted(context),
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kebijakan privasi')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: const [
        _PolicySection(
          title: 'Data yang diproses',
          body:
              'Cash+ membaca notifikasi dari package myBCA (com.bca.mybca.omni.android) '
              'dan, secara terbatas, preview email BCA dari Gmail atau Outlook. '
              'Dari notifikasi tersebut hanya diambil nominal, tipe, kategori, dan waktu.',
        ),
        _PolicySection(
          title: 'Yang tidak pernah disimpan',
          body:
              'Isi dan judul notifikasi mentah langsung dibuang setelah parsing. '
              'Cash+ tidak meminta atau menyimpan password, PIN, OTP, CVV, nomor kartu, '
              'maupun user ID perbankan. Tidak ada koneksi ke rekening BCA.',
        ),
        _PolicySection(
          title: 'Akun & autentikasi',
          body:
              'Login wajib memakai Firebase Authentication (email/password atau Google). '
              'Cash+ hanya menerima identitas dasar dari Firebase: ID akun, email, dan nama '
              'tampilan. Password dikelola sepenuhnya oleh Firebase/Google dan tidak pernah '
              'dilihat atau disimpan oleh aplikasi. Koneksi internet dipakai untuk login '
              'dan sinkronisasi.',
        ),
        _PolicySection(
          title: 'Penyimpanan & sinkronisasi',
          body:
              'Transaksi terstruktur disimpan terenkripsi di perangkat menggunakan '
              'Android Keystore dan EncryptedSharedPreferences. Setelah login, transaksi '
              'yang sama (nominal, tipe, kategori, merchant, waktu, status) disinkronkan ke '
              'Cloud Firestore di bawah akunmu agar bisa dipulihkan di perangkat lain. '
              'Isi/judul notifikasi mentah, kredensial bank, PIN, dan OTP tidak pernah ikut '
              'dikirim ke cloud.',
        ),
        _PolicySection(
          title: 'Sumber yang diizinkan',
          body:
              'Filter package dibatasi di dalam aplikasi. Notifikasi dari aplikasi lain '
              'diabaikan tanpa dibaca atau disimpan.',
        ),
        _PolicySection(
          title: 'Mencabut akses',
          body:
              'Buka Pengaturan Android → Notifikasi → Akses notifikasi, lalu matikan Cash+. '
              'Akses juga bisa dibuka dari halaman Pengaturan aplikasi.',
        ),
        _PolicySection(
          title: 'Menghapus data',
          body:
              'Pengaturan → Hapus semua data akun menghapus draf, riwayat, dan cadangan '
              'cloud untuk akun yang sedang masuk, lalu menghapus cache lokal. Keluar dari '
              'akun menghapus cache lokal di perangkat; data yang sudah tersinkron tetap '
              'tersimpan di cloud sampai kamu menghapusnya. Tindakan hapus bersifat permanen.',
        ),
      ],
    ),
  );
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: groundText(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(fontSize: 13, height: 1.55, color: muted(context)),
          ),
        ],
      ),
    ),
  );
}
