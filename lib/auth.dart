import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_config.dart';

class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.isGoogle = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool isGoogle;

  factory AuthUser.fromFirebase(User u) => AuthUser(
    uid: u.uid,
    email: u.email,
    displayName: u.displayName,
    isGoogle: u.providerData.any((p) => p.providerId == 'google.com'),
  );
}

/// User-facing auth error (already translated to Indonesian).
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class AuthApi {
  Stream<AuthUser?> authStateChanges();
  AuthUser? get currentUser;
  Future<void> signInWithEmail(String email, String password);
  Future<void> registerWithEmail(String email, String password, String name);
  Future<void> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
}

class FirebaseAuthApi implements AuthApi {
  FirebaseAuthApi([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(
    (u) => u == null ? null : AuthUser.fromFirebase(u),
  );

  @override
  AuthUser? get currentUser {
    final u = _auth.currentUser;
    return u == null ? null : AuthUser.fromFirebase(u);
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    }
  }

  @override
  Future<void> registerWithEmail(
    String email,
    String password,
    String name,
  ) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null) {
        final clean = name.trim();
        if (clean.isNotEmpty) {
          try {
            await user.updateDisplayName(clean);
          } catch (_) {}
        }
        try {
          await user.sendEmailVerification();
        } catch (_) {}
      }
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    if (!FirebaseConfig.googleConfigured) {
      throw const AuthFailure(
        'Login Google belum dikonfigurasi. Isi googleWebClientId di lib/firebase_config.dart.',
      );
    }
    try {
      final google = GoogleSignIn(
        scopes: const ['email'],
        serverClientId: FirebaseConfig.googleWebClientId,
      );
      final account = await google.signIn();
      if (account == null) throw const AuthFailure('Login Google dibatalkan.');
      final tokens = await account.authentication;
      final idToken = tokens.idToken;
      if (idToken == null) {
        throw const AuthFailure(
          'Token Google tidak didapat. Pastikan SHA-1 aplikasi terdaftar di Firebase/Google Cloud.',
        );
      }
      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: tokens.accessToken,
      );
      await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    } on PlatformException catch (e) {
      throw AuthFailure(
        'Login Google gagal (${e.code}). Periksa SHA-1 dan OAuth client Android.',
      );
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseError(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static AuthFailure _mapFirebaseError(
    FirebaseAuthException e,
  ) => AuthFailure(switch (e.code) {
    'invalid-email' => 'Format email tidak valid.',
    'user-disabled' => 'Akun ini dinonaktifkan.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Email atau password salah.',
    'email-already-in-use' => 'Email sudah terdaftar. Silakan masuk.',
    'weak-password' => 'Password terlalu lemah (minimal 6 karakter).',
    'network-request-failed' => 'Tidak ada koneksi internet. Coba lagi.',
    'too-many-requests' => 'Terlalu banyak percobaan. Coba lagi sebentar.',
    'operation-not-allowed' =>
      'Metode login ini belum diaktifkan di Firebase Console.',
    'account-exists-with-different-credential' =>
      'Email ini sudah terdaftar dengan metode lain. Masuk dengan email & password.',
    _ => 'Gagal autentikasi (${e.code}). Coba lagi.',
  });
}

class AuthController extends ChangeNotifier {
  AuthController(AuthApi? api, {this.bootError}) : _api = api {
    if (api == null) {
      initializing = false;
      _init.complete();
    } else {
      _sub = api.authStateChanges().listen(
        _onUser,
        onError: (Object _) {
          initializing = false;
          if (!_init.isCompleted) _init.complete();
          notifyListeners();
        },
      );
    }
  }

  /// Builds the production controller. Never throws: missing/invalid Firebase
  /// config yields an unconfigured controller that shows setup instructions.
  static Future<AuthController> boot() async {
    if (!FirebaseConfig.isConfigured) return AuthController(null);
    try {
      await Firebase.initializeApp(options: FirebaseConfig.options);
      final controller = AuthController(FirebaseAuthApi());
      await controller.initialized;
      return controller;
    } catch (e) {
      return AuthController(
        null,
        bootError: 'Firebase gagal diinisialisasi: $e',
      );
    }
  }

  final AuthApi? _api;
  final String? bootError;
  final Completer<void> _init = Completer<void>();
  StreamSubscription<AuthUser?>? _sub;

  AuthUser? user;
  bool initializing = true;

  bool get configured => _api != null;
  bool get signedIn => user != null;
  Future<void> get initialized => _init.future;

  void _onUser(AuthUser? u) {
    user = u;
    initializing = false;
    if (!_init.isCompleted) _init.complete();
    notifyListeners();
  }

  AuthApi _requireApi() {
    final api = _api;
    if (api == null) {
      throw const AuthFailure(
        'Login belum dikonfigurasi. Lihat FIREBASE_SETUP.md.',
      );
    }
    return api;
  }

  Future<void> signInWithEmail(String email, String password) =>
      _requireApi().signInWithEmail(email, password);

  Future<void> registerWithEmail(String email, String password, String name) =>
      _requireApi().registerWithEmail(email, password, name);

  Future<void> signInWithGoogle() => _requireApi().signInWithGoogle();

  Future<void> sendPasswordReset(String email) =>
      _requireApi().sendPasswordReset(email);

  Future<void> signOut() => _requireApi().signOut();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
