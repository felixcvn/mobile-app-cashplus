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
      body: ReceiptPaper(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
                children: [
                  const Row(
                    children: [
                      _Logo(),
                      SizedBox(width: 12),
                      Text(
                        'Cash+',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: kInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Block(
                    color: kHighlight,
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                    child: const Text(
                      'Uang rapi,\ntanpa catat manual.',
                      style: TextStyle(
                        fontSize: 34,
                        height: 1.08,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: kInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      'Cash+ membaca notifikasi transaksi myBCA, mengubahnya jadi draf, '
                      'lalu menunggu kamu mengonfirmasi. Tidak ada koneksi ke rekening BCA.',
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: muted(context),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _Step(
                    icon: Icons.notifications_active_outlined,
                    title: '1. Aktifkan akses notifikasi',
                    body:
                        'Android meneruskan notifikasi myBCA ke Cash+. Kamu bisa mencabutnya kapan saja.',
                  ),
                  const _Step(
                    icon: Icons.auto_awesome_outlined,
                    title: '2. Nominal dibaca otomatis',
                    body:
                        'Hanya notifikasi dari myBCA, Gmail, dan Outlook yang diproses. Isi notifikasi mentah langsung dibuang.',
                  ),
                  const _Step(
                    icon: Icons.fact_check_outlined,
                    title: '3. Tinjau sebelum dicatat',
                    body:
                        'Setiap draf masuk daftar tinjauan. Konfirmasi, edit, atau hapus sesuai keinginanmu.',
                  ),
                  const SizedBox(height: 6),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.lock_outline, size: 18, color: kInk),
                            SizedBox(width: 8),
                            Text(
                              'Privasi sejak awal',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: kInk,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Data transaksi disimpan terenkripsi di perangkat dan disinkronkan ke '
                          'akunmu agar tetap ada saat pindah HP. Tidak ada kredensial bank, PIN, '
                          'atau OTP.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: muted(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const PrivacyScreen(),
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            alignment: Alignment.centerLeft,
                          ),
                          child: const Text(
                            'Baca kebijakan privasi',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (repo.error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      repo.error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: kDanger,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (enabled) ...[
                    GradientButton(
                      onPressed: repo.markOnboarded,
                      child: const Text('Mulai pakai Cash+'),
                    ),
                    const SizedBox(height: 10),
                    const Row(
                      children: [
                        Icon(Icons.check_circle, size: 16, color: kIncome),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Akses aktif. Draf transaksi akan muncul otomatis.',
                            style: TextStyle(
                              fontSize: 12,
                              color: kIncome,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    GradientButton(
                      onPressed: repo.openNotificationSettings,
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.settings_outlined, size: 18, color: kInk),
                          SizedBox(width: 8),
                          Text('Aktifkan akses notifikasi'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.info_outline, size: 16),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Setelah mengaktifkan, kembali ke aplikasi ini.',
                            style: TextStyle(
                              fontSize: 12,
                              color: muted(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: repo.markOnboarded,
                      child: const Text('Lewati dulu, catat manual saja'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// App mark: a yellow tile with a black outline and "C+".
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: blockDecoration(kHighlight, context),
    child: const Text(
      'C+',
      style: TextStyle(
        color: kInk,
        fontSize: 17,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
      ),
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: blockDecoration(kDraft, context),
          child: Icon(icon, size: 22, color: kInk),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: groundText(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: muted(context),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
