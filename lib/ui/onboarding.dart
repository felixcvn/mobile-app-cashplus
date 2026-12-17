import 'package:flutter/material.dart';

import '../native.dart';
import 'common.dart';
import 'settings.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.repo});

  final AppRepository repo;

  @override
  Widget build(BuildContext context) {
    final enabled = repo.enabled;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          const Positioned.fill(child: AuroraBackground()),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              gradient: const LinearGradient(colors: [kCyan, kViolet]),
                              boxShadow: [
                                BoxShadow(color: kCyan.withValues(alpha: 0.35), blurRadius: 16),
                              ],
                            ),
                            child: const Text(
                              'C+',
                              style: TextStyle(
                                color: Color(0xFF06121A),
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            'Cash+',
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: kInk),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      const Text(
                        'Uang rapi,\ntanpa catat manual.',
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: kInk,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Cash+ membaca notifikasi transaksi myBCA, mengubahnya jadi draf, '
                        'lalu menunggu kamu mengonfirmasi. Tidak ada koneksi ke rekening BCA.',
                        style: TextStyle(fontSize: 14.5, height: 1.5, color: kMuted),
                      ),
                      const SizedBox(height: 26),
                      const _Step(
                        icon: Icons.notifications_active_outlined,
                        title: '1. Aktifkan akses notifikasi',
                        body: 'Android meneruskan notifikasi myBCA ke Cash+. Kamu bisa mencabutnya kapan saja.',
                      ),
                      const _Step(
                        icon: Icons.auto_awesome_outlined,
                        title: '2. Nominal dibaca otomatis',
                        body: 'Hanya notifikasi dari myBCA, Gmail, dan Outlook yang diproses. Isi notifikasi mentah langsung dibuang.',
                      ),
                      const _Step(
                        icon: Icons.fact_check_outlined,
                        title: '3. Tinjau sebelum dicatat',
                        body: 'Setiap draf masuk daftar tinjauan. Konfirmasi, edit, atau hapus sesuai keinginanmu.',
                      ),
                      const SizedBox(height: 8),
                      SurfaceCard(
                        tint: kCyan,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.lock_outline, size: 18, color: kCyan),
                                SizedBox(width: 8),
                                Text(
                                  'Privasi sejak awal',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: kInk),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Data transaksi disimpan terenkripsi di perangkat dan disinkronkan ke '
                              'akunmu agar tetap ada saat pindah HP. Tidak ada kredensial bank, PIN, '
                              'atau OTP.',
                              style: TextStyle(fontSize: 13, height: 1.45, color: kMuted),
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const PrivacyScreen()),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                alignment: Alignment.centerLeft,
                              ),
                              child: const Text('Baca kebijakan privasi'),
                            ),
                          ],
                        ),
                      ),
                      if (repo.error != null) ...[
                        const SizedBox(height: 16),
                        SurfaceCard(
                          tint: kAmber,
                          child: Text(
                            repo.error!,
                            style: const TextStyle(fontSize: 12, color: kAmber, height: 1.4),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                  child: Column(
                    children: [
                      if (enabled)
                        GradientButton(
                          onPressed: repo.markOnboarded,
                          child: const Text('Mulai pakai Cash+'),
                        )
                      else
                        GradientButton(
                          onPressed: repo.openNotificationSettings,
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.settings_outlined, size: 18, color: Color(0xFF06121A)),
                              SizedBox(width: 8),
                              Text('Aktifkan akses notifikasi'),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            enabled ? Icons.check_circle : Icons.info_outline,
                            size: 16,
                            color: enabled ? kMint : kMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              enabled
                                  ? 'Akses aktif. Draf transaksi akan muncul otomatis.'
                                  : 'Setelah mengaktifkan, kembali ke aplikasi ini.',
                              style: TextStyle(fontSize: 12, color: enabled ? kMint : kMuted),
                            ),
                          ),
                        ],
                      ),
                      if (!enabled)
                        TextButton(
                          onPressed: repo.markOnboarded,
                          child: const Text('Lewati dulu, catat manual saja'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: kCyan.withValues(alpha: 0.12),
                border: Border.all(color: kCyan.withValues(alpha: 0.32)),
              ),
              child: Icon(icon, size: 19, color: kCyan),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: kInk)),
                  const SizedBox(height: 4),
                  Text(body, style: const TextStyle(fontSize: 13, height: 1.4, color: kMuted)),
                ],
              ),
            ),
          ],
        ),
      );
}
