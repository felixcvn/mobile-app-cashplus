import 'package:firebase_core/firebase_core.dart';

/// Firebase client configuration for Cash+.
///
/// Isi nilai di bawah dari Firebase Console (lihat FIREBASE_SETUP.md).
/// Nilai ini bukan rahasia server: API key & app ID memang tertanam di aplikasi.
/// Sengaja tidak memakai google-services.json / plugin Google Services supaya
/// project tetap bisa di-build dan dites sebelum project Firebase dibuat.
class FirebaseConfig {
  FirebaseConfig._();

  static const apiKey = 'AIzaSyB52t-NCk_zjOcdMIKEJVfXkFhfO4q95h8';
  static const appId = '1:65731832158:android:b9d0ee0976cedae5d007cf';
  static const messagingSenderId = '65731832158';
  static const projectId = 'cashplus-32b34';

  /// Opsional; boleh dibiarkan placeholder.
  static const storageBucket = 'cashplus-32b34.firebasestorage.app';

  /// Web client ID (OAuth 2.0) dari Google Cloud Console / Firebase Auth.
  /// Wajib agar tombol "Lanjutkan dengan Google" mendapat idToken.
  static const googleWebClientId =
      '65731832158-jj79vq5hq8cqsuheokk58k18r1n30hb3.apps.googleusercontent.com';

  static bool _filled(String v) => v.isNotEmpty && !v.startsWith('PASTE_');

  static bool get isConfigured =>
      _filled(apiKey) &&
      _filled(appId) &&
      _filled(messagingSenderId) &&
      _filled(projectId);

  static bool get googleConfigured =>
      isConfigured && _filled(googleWebClientId);

  static FirebaseOptions get options => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    storageBucket: _filled(storageBucket) ? storageBucket : null,
  );
}
