import 'package:dio/dio.dart';

import 'api_client.dart';

String _s(Object? v) => (v ?? '').toString();
String? _o(Object? v) => v?.toString();

class AppNotification {
  final String id;
  final String kind;
  final String title;
  final String body;
  final String? contributionId;
  final String? receiptNo;
  final bool isRead;
  final String? readAt;
  final String createdAt;

  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    this.contributionId,
    this.receiptNo,
    required this.isRead,
    this.readAt,
    required this.createdAt,
  });

  bool get isVoided => kind == 'CONTRIBUTION_VOIDED';

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _s(j['id']),
        kind: _s(j['kind']),
        title: _s(j['title']),
        body: _s(j['body']),
        contributionId: _o(j['contribution_id']),
        receiptNo: _o(j['receipt_no']),
        isRead: j['is_read'] == true,
        readAt: _o(j['read_at']),
        createdAt: _s(j['created_at']),
      );
}

Future<void> registerDeviceToken(
  String token, {
  String platform = 'android',
}) async {
  try {
    await dio.post(
      '/notifications/device-token',
      data: {'token': token, 'platform': platform},
    );
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<void> deleteDeviceToken(String token) async {
  try {
    await dio.delete(
      '/notifications/device-token',
      data: {'token': token},
    );
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<int> getUnreadNotificationCount() async {
  try {
    final res = await dio.get('/notifications/unread-count');
    final data = res.data as Map<String, dynamic>;
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<List<AppNotification>> listNotifications({int limit = 50}) async {
  try {
    final res = await dio.get(
      '/notifications',
      queryParameters: {'limit': limit},
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<AppNotification> markNotificationRead(String id) async {
  try {
    final res = await dio.post('/notifications/$id/read');
    return AppNotification.fromJson(res.data as Map<String, dynamic>);
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<void> markAllNotificationsRead() async {
  try {
    await dio.post('/notifications/read-all');
  } on DioException catch (e) {
    throw parseError(e);
  }
}
