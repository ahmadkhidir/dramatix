/// Application configuration — API base URLs, timeouts, and app constants.
///
/// All values are read from compile-time constants or environment.
/// In a production app, these would come from a .env file or
/// platform-specific configuration (Android/iOS build flavors).
library;

/// Central configuration for the Dramatix Flutter app.
final class AppConfig {
  AppConfig._();

  /// Base URL for the Dramatix API.
  ///
  /// Local development: http://10.0.2.2:8000 (Android emulator → host).
  /// Physical device: use your machine's LAN IP.
  /// Production: https://api.dramatix.com
  static const String apiBaseUrl = String.fromEnvironment(
    'DRAMATIX_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// API version prefix applied to all requests.
  static const String apiVersion = 'v1';

  /// Fully qualified API base URL with version prefix.
  static String get apiUrl => '$apiBaseUrl/api/$apiVersion';

  /// HTTP request timeout duration.
  static const Duration requestTimeout = Duration(seconds: 15);

  /// Maximum retries for failed API calls.
  static const int maxRetries = 2;
}
