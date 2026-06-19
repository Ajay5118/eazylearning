/// Runtime configuration for the EazyConcepts backend.
class AppConfig {
  AppConfig._();

  /// Override at build/run time:
  /// `flutter run --dart-define=API_BASE_URL=https://eazyconcepts.com`
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://eazyconcepts.com',
  );

  /// When false, bundled JSON is used (tests / offline demo).
  static const bool useRemoteApi = bool.fromEnvironment(
    'USE_REMOTE_API',
    defaultValue: true,
  );

  /// Google Sign-In — uses Web client ID from Firebase (override via dart-define).
  static const bool enableGoogleSignIn = bool.fromEnvironment(
    'ENABLE_GOOGLE_SIGN_IN',
    defaultValue: true,
  );

  /// Web OAuth client ID (`client_type: 3` in google-services.json).
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '164636787051-ouf1avt9ddg1o66q5i8f02f1ukjdc143.apps.googleusercontent.com',
  );

  static bool get isGoogleSignInConfigured =>
      enableGoogleSignIn && googleServerClientId.isNotEmpty;
}
