/// Build-time configuration: `flutter run --dart-define-from-file=env/local.json`.
abstract final class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://127.0.0.1:54321');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Raster tiles (self-hosted tileserver-gl in production, see infra/README.md).
  static const tileUrl =
      String.fromEnvironment('TILE_URL', defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');
  static const tileAttribution = String.fromEnvironment('TILE_ATTRIBUTION', defaultValue: '© OpenStreetMap contributors');

  /// Public URL of the web app (QR codes in PDF reports lead here).
  static const webAppUrl = String.fromEnvironment('WEB_APP_URL', defaultValue: 'http://127.0.0.1:8080');

  /// GPS: store a point every [trackInterval] or after [trackDistanceMeters] (BR-27).
  static const trackInterval = Duration(seconds: 90);
  static const trackDistanceMeters = 500.0;
  static const syncInterval = Duration(seconds: 60);

  static const maxVideoSeconds = 15;

  /// Demo/screenshots only: render the phone-only driver trip UI in a web build.
  static const screenshotMode = bool.fromEnvironment('SCREENSHOT_MODE');
  static const languages = ['ru', 'kk', 'en', 'fa'];

  /// Drivers sign in with their phone and a password issued by the dispatcher
  /// (Edge Function driver-account). Under the hood the login is an e-mail in a
  /// reserved domain that no real mailbox has.
  static const driverLoginDomain = 'drivers.kvin.invalid';
  static String driverLoginEmail(String phoneDigits) => '$phoneDigits@$driverLoginDomain';
}
