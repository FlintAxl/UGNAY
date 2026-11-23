import 'package:dio/dio.dart';

import 'api_client.dart';
import 'config.dart';

String _s(Object? v) => (v ?? '').toString();
String? _o(Object? v) => v?.toString();

// Public announcements use a plain Dio so guest views or expired local tokens
// on the landing screen never trigger staff token-refresh redirects.
final Dio _publicDio = Dio(
  BaseOptions(
    baseUrl: AppConfig.baseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
  ),
);

class Announcement {
  final String id;
  final String title;
  final String body;
  final String? expiresAt;
  final String status;
  final String createdByName;
  final String createdAt;
  final String updatedAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    this.expiresAt,
    required this.status,
    required this.createdByName,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isExpired => status == 'EXPIRED';

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
        id: _s(j['id']),
        title: _s(j['title']),
        body: _s(j['body']),
        expiresAt: _o(j['expires_at']),
        status: _s(j['status']),
        createdByName: _s(j['created_by_name']),
        createdAt: _s(j['created_at']),
        updatedAt: _s(j['updated_at']),
      );
}

// ============================================================ Public API

Future<List<Announcement>> listPublicAnnouncements({int? limit}) async {
  try {
    final res = await _publicDio.get(
      '/announcements',
      queryParameters: {'limit': ?limit},
    );
    return (res.data as List)
        .map((e) => Announcement.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  } catch (e) {
    throw parseError(e);
  }
}

Future<Announcement> getPublicAnnouncement(String id) async {
  try {
    final res = await _publicDio.get('/announcements/$id');
    return Announcement.fromJson(Map<String, dynamic>.from(res.data as Map));
  } catch (e) {
    throw parseError(e);
  }
}

// ============================================================ Admin API

Future<List<Announcement>> listAdminAnnouncements({String? status}) async {
  try {
    final res = await dio.get(
      '/admin/announcements',
      queryParameters: {'status': ?status},
    );
    return (res.data as List)
        .map((e) => Announcement.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  } catch (e) {
    throw parseError(e);
  }
}

Future<Announcement> createAnnouncement({
  required String title,
  required String body,
  String? expiresAt,
}) async {
  try {
    final res = await dio.post(
      '/admin/announcements',
      data: {
        'title': title,
        'body': body,
        'expires_at': expiresAt,
      },
    );
    return Announcement.fromJson(Map<String, dynamic>.from(res.data as Map));
  } catch (e) {
    throw parseError(e);
  }
}

Future<Announcement> updateAnnouncement(
  String id, {
  required String title,
  required String body,
  String? expiresAt,
}) async {
  try {
    final res = await dio.put(
      '/admin/announcements/$id',
      data: {
        'title': title,
        'body': body,
        'expires_at': expiresAt,
      },
    );
    return Announcement.fromJson(Map<String, dynamic>.from(res.data as Map));
  } catch (e) {
    throw parseError(e);
  }
}

Future<void> deleteAnnouncement(String id) async {
  try {
    await dio.delete('/admin/announcements/$id');
  } catch (e) {
    throw parseError(e);
  }
}
