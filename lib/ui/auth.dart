import 'package:flutter/material.dart';

import '../auth.dart';
import 'common.dart';

class AuthSetupScreen extends StatelessWidget {
  const AuthSetupScreen({super.key, this.bootError});

  final String? bootError;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
      children: [
        const _BrandMark(),
        const SizedBox(height: 28),
        const Block(
          color: kHighlight,
          padding: EdgeInsets.fromLTRB(18, 20, 18, 20),
          child: Text(
            'Login belum\ndikonfigurasi.',
            style: TextStyle(
              fontSize: 32,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -1,
              color: kInk,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Tilik wajib login dan menyinkronkan data ke akun. Supaya bisa dipakai, '
          'project Firebase perlu dihubungkan dulu.',
          style: TextStyle(fontSize: 14.5, height: 1.5, color: muted(context)),
        ),
        if (bootError != null) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: blockDecoration(kDanger, context),
            child: Text(
              bootError!,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: kPaper,
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SetupStep(
                '1',
                'Buat project Firebase & aplikasi Android',
                'Package name: id.rapicash.rapicash. Tambahkan SHA-1 debug/release.',
              ),
              _SetupStep(
                '2',
                'Aktifkan provider',
                'Authentication → Sign-in method: Email/Password dan Google.',
              ),
              _SetupStep(
                '3',
                'Salin nilai konfigurasi',
                'Isi lib/firebase_config.dart dengan API key, App ID, Sender ID, '
                    'Project ID, dan Web client ID.',
              ),
              _SetupStep(
                '4',
                'Pasang Firestore rules lalu build ulang',
                'Ikuti langkah lengkap di FIREBASE_SETUP.md, lalu jalankan '
                    'flutter build apk --release.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'APK yang tidak memiliki konfigurasi ini sengaja tidak bisa melewati layar login.',
          style: TextStyle(fontSize: 12, height: 1.45, color: muted(context)),
        ),
      ],
    ),
  );
}

class _SetupStep extends StatelessWidget {
  const _SetupStep(this.number, this.title, this.body);

  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: blockDecoration(kHighlight, context),
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: kInk,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: groundText(context),
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: TextStyle(
                  fontSize: 12.5,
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

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});

  final AuthController auth;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _register = false;
  bool _googleBusy = false;
  String? _googleError;

  Future<void> _google() async {
    if (_googleBusy) return;
    setState(() {
      _googleBusy = true;
      _googleError = null;
    });
    try {
      await widget.auth.signInWithGoogle();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _googleError = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _googleError = 'Login Google gagal. Coba lagi.');
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _googleBusy;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 34),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _BrandMark(),
                const SizedBox(height: 26),
                Block(
                  color: kHighlight,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                  child: Text(
                    _register ? 'Buat akun\nTilik.' : 'Masuk ke\nTilik.',
                    style: const TextStyle(
                      fontSize: 34,
                      height: 1.08,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: kInk,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Transaksi tersimpan terenkripsi di HP dan tersinkron ke akunmu, '
                  'jadi pindah perangkat datanya tetap ikut.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: muted(context),
                  ),
                ),
                const SizedBox(height: 22),
                _register
                    ? _RegisterForm(auth: widget.auth)
                    : _LoginForm(auth: widget.auth),
                const SizedBox(height: 18),
                const _OrDivider(),
                const SizedBox(height: 18),
                _GoogleButton(busy: busy, onTap: _google),
                if (_googleError != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBox(_googleError!),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _register ? 'Sudah punya akun?' : 'Belum punya akun?',
                      style: TextStyle(fontSize: 13, color: muted(context)),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => setState(() {
                              _register = !_register;
                              _googleError = null;
                            }),
                      child: Text(_register ? 'Masuk' : 'Daftar'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: muted(context)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Kredensial login dikelola Firebase Authentication. Tilik tidak pernah '
                        'meminta PIN, OTP, atau kredensial myBCA.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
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
      ),
      const SizedBox(width: 14),
      Text(
        'Tilik',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: groundText(context),
        ),
      ),
    ],
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Divider(color: outline(context), thickness: 2, height: 2),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'atau',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: muted(context),
          ),
        ),
      ),
      Expanded(
        child: Divider(color: outline(context), thickness: 2, height: 2),
      ),
    ],
  );
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: OutlinedButton(
      onPressed: busy ? null : onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: kPaper,
        foregroundColor: kInk,
        side: const BorderSide(color: kInk, width: kBorder),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2, color: kInk),
            )
          : const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _GoogleMark(),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Lanjutkan dengan Google',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: kInk,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ],
            ),
    ),
  );
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: kInk),
    child: const Text(
      'G',
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w900,
        color: kPaper,
        height: 1,
      ),
    ),
  );
}

/// Failure: red block, white text.
class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    decoration: blockDecoration(kDanger, context, shadow: false),
    child: Text(
      message,
      style: const TextStyle(
        fontSize: 12.5,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: kPaper,
      ),
    ),
  );
}

String? _emailValidator(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Email wajib diisi.';
  if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(s))
    return 'Format email tidak valid.';
  return null;
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.auth});

  final AuthController auth;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signInWithEmail(_email.text, _password.text);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Gagal masuk. Periksa koneksi lalu coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final input = TextEditingController(text: _email.text.trim());
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lupa password?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kami akan mengirim tautan reset password ke email akunmu.',
              style: TextStyle(fontSize: 13.5, height: 1.45),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: input,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline, size: 19),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    final email = input.text.trim();
    input.dispose();
    if (send != true || !mounted) return;
    final invalid = _emailValidator(email);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    try {
      await widget.auth.sendPasswordReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email reset password sudah dikirim. Cek inbox/spam.'),
        ),
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Gagal mengirim email reset. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            validator: _emailValidator,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'nama@email.com',
              prefixIcon: Icon(Icons.mail_outline, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            validator: (v) =>
                (v ?? '').isEmpty ? 'Password wajib diisi.' : null,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline, size: 19),
              suffixIcon: IconButton(
                tooltip: _obscure
                    ? 'Tampilkan password'
                    : 'Sembunyikan password',
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                  color: muted(context),
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy ? null : _forgotPassword,
              child: const Text(
                'Lupa password?',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          if (_error != null) ...[
            _ErrorBox(_error!),
            const SizedBox(height: 12),
          ],
          GradientButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: kInk,
                    ),
                  )
                : const Text('Masuk'),
          ),
        ],
      ),
    ),
  );
}

class _RegisterForm extends StatefulWidget {
  const _RegisterForm({required this.auth});

  final AuthController auth;

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _passwordValidator(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return 'Password wajib diisi.';
    if (s.length < 8) return 'Password minimal 8 karakter.';
    if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
      return 'Gunakan kombinasi huruf dan angka.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.registerWithEmail(
        _email.text,
        _password.text,
        _name.text,
      );
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Gagal membuat akun. Periksa koneksi lalu coba lagi.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Nama wajib diisi.' : null,
            decoration: const InputDecoration(
              labelText: 'Nama',
              hintText: 'Nama kamu',
              prefixIcon: Icon(Icons.person_outline, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            validator: _emailValidator,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'nama@email.com',
              prefixIcon: Icon(Icons.mail_outline, size: 19),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: _passwordValidator,
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: 'Minimal 8 karakter, huruf dan angka',
              helperStyle: TextStyle(fontSize: 11, color: muted(context)),
              prefixIcon: const Icon(Icons.lock_outline, size: 19),
              suffixIcon: IconButton(
                tooltip: _obscure
                    ? 'Tampilkan password'
                    : 'Sembunyikan password',
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                  color: muted(context),
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirm,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onFieldSubmitted: (_) => _submit(),
            validator: (v) =>
                v != _password.text ? 'Konfirmasi password tidak sama.' : null,
            decoration: const InputDecoration(
              labelText: 'Ulangi password',
              prefixIcon: Icon(Icons.lock_reset_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            _ErrorBox(_error!),
            const SizedBox(height: 12),
          ],
          GradientButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: kInk,
                    ),
                  )
                : const Text('Daftar'),
          ),
        ],
      ),
    ),
  );
}
