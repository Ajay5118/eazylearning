import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_config.dart';

/// Thin wrapper around [GoogleSignIn] for EazyLearning.
class GoogleSignInService {
  GoogleSignInService._();

  static GoogleSignIn? _instance;

  static GoogleSignIn get _client {
    _instance ??= GoogleSignIn(
      serverClientId: AppConfig.googleServerClientId.isEmpty
          ? null
          : AppConfig.googleServerClientId,
      scopes: const ['email', 'profile'],
    );
    return _instance!;
  }

  /// Returns a Google ID token, or null if the user cancelled.
  static Future<String?> signInForIdToken() async {
    if (!AppConfig.isGoogleSignInConfigured) {
      throw StateError('Google Sign-In is not configured');
    }

    final account = await _client.signIn();
    if (account == null) return null;

    final auth = await account.authentication;
    return auth.idToken;
  }

  static Future<void> signOut() async {
    if (_instance != null) {
      await _instance!.signOut();
    }
  }
}
