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
        content: Text(failed ? (sync.error ?? 'Sinkronisasi gagal.') : 'Sinkronisasi selesai.'),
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: failed ? kDanger : kCyan,
              foregroundColor: failed ? Colors.white : const Color(0xFF041018),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal keluar: $e')),
      );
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
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kDanger, foregroundColor: Colors.white),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Semua data akun dihapus.')),
      );
    } on SyncFailure catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal menghapus data. Periksa koneksi internet.')),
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
    final initial = initialSource.isEmpty ? '?' : initialSource[0].toUpperCase();
    final syncing = sync.status == SyncStatus.syncing;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
      children: [
        const Text('Pengaturan', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: kInk)),
        const SizedBox(height: 18),
        SurfaceCard(
          tint: kCyan,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [kCyan, kViolet]),
                    ),
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF06121A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: kInk),
                        ),
                        if (email.isNotEmpty)
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                        const SizedBox(height: 2),
                        Text(
                          user?.isGoogle == true ? 'Masuk dengan Google' : 'Masuk dengan email',
                          style: const TextStyle(fontSize: 11, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: kLine),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SyncStatusIcon(sync: sync),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _syncTitle(sync),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: kInk),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _syncSubtitle(sync),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: sync.status == SyncStatus.failed ? kDanger : kMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
                        foregroundColor: kDanger,
                        side: BorderSide(color: kDanger.withValues(alpha: 0.35)),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 17),
                      label: const Text('Keluar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SurfaceCard(
          tint: repo.enabled ? kMint : kAmber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: repo.enabled ? kMint : kAmber,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (repo.enabled ? kMint : kAmber).withValues(alpha: 0.6),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      repo.enabled ? 'Akses notifikasi aktif' : 'Akses notifikasi belum aktif',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: kInk),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                repo.enabled
                    ? 'Cash+ memantau hanya sumber yang diizinkan. Draf baru muncul otomatis.'
                    : 'Tanpa akses ini, transaksi myBCA tidak bisa dideteksi otomatis. '
                        'Kamu masih bisa mencatat manual.',
                style: const TextStyle(fontSize: 13, height: 1.45, color: kMuted),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: repo.openNotificationSettings,
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Buka pengaturan notifikasi'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionLabel('Sumber yang dipantau'),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: const Column(
            children: [
              _SourceRow(
                title: 'Notifikasi myBCA',
                subtitle: 'com.bca.mybca.omni.android · sumber utama',
                icon: Icons.account_balance_wallet_outlined,
              ),
              Divider(height: 1, indent: 56, color: kLine),
              _SourceRow(
                title: 'Gmail',
                subtitle: 'com.google.android.gm · preview email BCA, selalu perlu tinjauan',
                icon: Icons.mail_outline,
              ),
              Divider(height: 1, indent: 56, color: kLine),
              _SourceRow(
                title: 'Outlook',
                subtitle: 'com.microsoft.office.outlook · preview email BCA, selalu perlu tinjauan',
                icon: Icons.alternate_email,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Notifikasi dari aplikasi lain diabaikan tanpa dibaca. Isi/judul notifikasi mentah '
          'tidak disimpan di disk, tidak dikirim ke server, dan tidak masuk log produksi.',
          style: TextStyle(fontSize: 11, height: 1.45, color: kMuted),
        ),
        const SizedBox(height: 24),
        const SectionLabel('Privasi & data'),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined, color: kCyan),
                title: const Text('Kebijakan privasi', style: TextStyle(color: kInk)),
                subtitle: const Text(
                  'Cara Cash+ memproses, menyimpan, dan menyinkronkan data',
                  style: TextStyle(color: kMuted, fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right, color: kMuted),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                ),
              ),
              const Divider(height: 1, indent: 56, color: kLine),
              ListTile(
                leading: const Icon(Icons.delete_forever_outlined, color: kDanger),
                title: const Text('Hapus semua data akun', style: TextStyle(color: kDanger)),
                subtitle: const Text(
                  'Draf, riwayat, dan cadangan cloud akun ini',
                  style: TextStyle(color: kMuted, fontSize: 12),
                ),
                onTap: () => _deleteAll(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionLabel('Tentang'),
        const SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cash+ 1.0', style: TextStyle(fontWeight: FontWeight.w700, color: kInk)),
              SizedBox(height: 6),
              Text(
                'Pemantauan cash flow pribadi dari notifikasi myBCA dengan akun dan sinkronisasi cloud. '
                'Aplikasi ini tidak terhubung ke rekening BCA dan tidak meminta kredensial bank.',
                style: TextStyle(fontSize: 12, height: 1.45, color: kMuted),
              ),
            ],
          ),
        ),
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

class _SyncStatusIcon extends StatelessWidget {
  const _SyncStatusIcon({required this.sync});

  final SyncController sync;

  @override
  Widget build(BuildContext context) {
    if (sync.status == SyncStatus.syncing) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: kCyan),
      );
    }
    final (icon, color) = switch (sync.status) {
      SyncStatus.synced => (Icons.cloud_done_outlined, kMint),
      SyncStatus.failed => (Icons.cloud_off_outlined, kDanger),
      _ => (Icons.cloud_queue_outlined, kMuted),
    };
    return Icon(icon, size: 20, color: color);
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.title, required this.subtitle, required this.icon});

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: kCyan),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: kInk)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: kMuted)),
      );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(title: const Text('Kebijakan privasi')),
        body: Stack(
          children: [
            const Positioned.fill(child: AuroraBackground()),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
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
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kInk)),
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(fontSize: 13, height: 1.55, color: kMuted)),
            ],
          ),
        ),
      );
}
