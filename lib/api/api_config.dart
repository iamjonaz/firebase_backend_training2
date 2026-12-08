/// Alamat backend API (notification_api).
///
/// - HP fisik (WiFi)  : http://192.168.137.189:5000/api
/// - Emulator Android : http://10.0.2.2:5000/api
///
/// Bisa diganti tanpa mengubah kode:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:5000/api
class ApiConfig {
  ApiConfig._();
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.137.189:5000/api',
  );

  /// Batas waktu menunggu respons server.
  static const Duration timeout = Duration(seconds: 15);
}