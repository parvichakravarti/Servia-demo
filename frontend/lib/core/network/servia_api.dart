import 'dart:convert';
import 'package:http/http.dart' as http;

class ServiaApi {
  ServiaApi._();
  static final instance = ServiaApi._();
  // Set --dart-define=SERVIA_API_URL=https://your-api-host/api
  static const baseUrl = String.fromEnvironment('SERVIA_API_URL',
      defaultValue: 'http://localhost:8080/api');
  Future<bool> get healthy async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 3));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<dynamic>?> getServices() async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl/services'))
          .timeout(const Duration(seconds: 5));
      if (r.statusCode == 200) return jsonDecode(r.body) as List<dynamic>;
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> createBooking(Map<String, dynamic> body) async {
    try {
      final r = await http
          .post(Uri.parse('$baseUrl/bookings'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode < 300) return jsonDecode(r.body);
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> demoLogin(String phone, String role) async {
    try {
      final r = await http.post(Uri.parse('$baseUrl/auth/demo-login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone, 'role': role}));
      if (r.statusCode < 300) return jsonDecode(r.body);
    } catch (_) {}
    return null;
  }
}
