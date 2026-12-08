import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthSession {
  final String accessToken;
  final String refreshToken;
  final String role;
  final String? membershipType;
  final String fullName;

  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.role,
    required this.fullName,
    this.membershipType,
  });
}

/// Keeps JWTs in the platform's secure storage (Keystore on Android).
class TokenStorage {
  static const _storage = FlutterSecureStorage();
  static const _walkthroughSeenKey = 'landing_walkthrough_seen';

  static Future<void> save(AuthSession s) async {
    await _storage.write(key: 'access_token', value: s.accessToken);
    await _storage.write(key: 'refresh_token', value: s.refreshToken);
    await _storage.write(key: 'role', value: s.role);
    await _storage.write(key: 'full_name', value: s.fullName);
    if (s.membershipType != null) {
      await _storage.write(key: 'membership_type', value: s.membershipType);
    } else {
      await _storage.delete(key: 'membership_type');
    }
  }

  static Future<String?> accessToken() => _storage.read(key: 'access_token');
  static Future<String?> refreshToken() => _storage.read(key: 'refresh_token');
  static Future<String?> role() => _storage.read(key: 'role');
  static Future<String?> fullName() => _storage.read(key: 'full_name');
  static Future<String?> membershipType() => _storage.read(key: 'membership_type');

  static Future<void> saveAccessToken(String token) =>
      _storage.write(key: 'access_token', value: token);

  static Future<bool> hasSeenLandingWalkthrough() async =>
      (await _storage.read(key: _walkthroughSeenKey)) == '1';

  static Future<void> markLandingWalkthroughSeen() =>
      _storage.write(key: _walkthroughSeenKey, value: '1');

  static Future<void> clear() async {
    await Future.wait([
      _storage.delete(key: 'access_token'),
      _storage.delete(key: 'refresh_token'),
      _storage.delete(key: 'role'),
      _storage.delete(key: 'full_name'),
      _storage.delete(key: 'membership_type'),
    ]);
  }
}