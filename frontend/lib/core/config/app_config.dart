/// Public compile-time configuration for SCWMS Flutter Web.
/// Never store secrets or database credentials here.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8070',
  );

  /// Opt-in isolated fixture mode for UI development and visual QA when
  /// the backend runtime is unavailable. Defaults to false (live REST API).
  static const bool useFixtures = bool.fromEnvironment(
    'USE_FIXTURES',
    defaultValue: false,
  );
}
