import 'package:dio/dio.dart';

import 'api_client.dart';

String _s(Object? v) => (v ?? '').toString();
String? _o(Object? v) => v?.toString();

/// Formats a decimal string like "1234.5" as "1,234.50".
String formatPeso(String raw) {
  final parsed = double.tryParse(raw.trim()) ?? 0.0;
  final fixed = parsed.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final dec = parts[1];
  final negative = whole.startsWith('-');
  final digits = negative ? whole.substring(1) : whole;
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromEnd = digits.length - i;
    if (i > 0 && fromEnd % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '${negative ? '-' : ''}$buf.$dec';
}

class ContributionSummary {
  final bool eligible;
  final String? membershipType;
  final String shareCapitalTotal;
  final String savingsTotal;
  final String unitedTulongTotal;
  final String totalContributed;
  final int paymentsCount;
  final bool paidThisWeek;
  final String currentWeekStart;
  final String currentWeekEnd;
  final String currentWeekLabel;
  final String? lastPaymentAt;

  const ContributionSummary({
    required this.eligible,
    this.membershipType,
    required this.shareCapitalTotal,
    required this.savingsTotal,
    required this.unitedTulongTotal,
    required this.totalContributed,
    required this.paymentsCount,
    required this.paidThisWeek,
    required this.currentWeekStart,
    required this.currentWeekEnd,
    required this.currentWeekLabel,
    this.lastPaymentAt,
  });

  factory ContributionSummary.fromJson(Map<String, dynamic> j) =>
      ContributionSummary(
        eligible: j['eligible'] == true,
        membershipType: _o(j['membership_type']),
        shareCapitalTotal: _s(j['share_capital_total']),
        savingsTotal: _s(j['savings_total']),
        unitedTulongTotal: _s(j['united_tulong_total']),
        totalContributed: _s(j['total_contributed']),
        paymentsCount: (j['payments_count'] as num?)?.toInt() ?? 0,
        paidThisWeek: j['paid_this_week'] == true,
        currentWeekStart: _s(j['current_week_start']),
        currentWeekEnd: _s(j['current_week_end']),
        currentWeekLabel: _s(j['current_week_label']),
        lastPaymentAt: _o(j['last_payment_at']),
      );
}

class ContributionRecord {
  final String id;
  final String receiptNo;
  final String memberId;
  final String memberName;
  final String memberEmail;
  final String amount;
  final String shareCapital;
  final String savings;
  final String unitedTulong;
  final String paidDate;
  final String paidAt;
  final String weekStart;
  final String weekEnd;
  final String weekLabel;
  final String? notes;
  final String status;
  final String recordedBy;
  final String recordedByName;
  final String recordedAt;
  final String? voidedBy;
  final String? voidedByName;
  final String? voidedAt;
  final String? voidReason;

  const ContributionRecord({
    required this.id,
    required this.receiptNo,
    required this.memberId,
    required this.memberName,
    required this.memberEmail,
    required this.amount,
    required this.shareCapital,
    required this.savings,
    required this.unitedTulong,
    required this.paidDate,
    required this.paidAt,
    required this.weekStart,
    required this.weekEnd,
    required this.weekLabel,
    this.notes,
    required this.status,
    required this.recordedBy,
    required this.recordedByName,
    required this.recordedAt,
    this.voidedBy,
    this.voidedByName,
    this.voidedAt,
    this.voidReason,
  });

  bool get isVoided => status == 'VOIDED';

  factory ContributionRecord.fromJson(Map<String, dynamic> j) =>
      ContributionRecord(
        id: _s(j['id']),
        receiptNo: _s(j['receipt_no']),
        memberId: _s(j['member_id']),
        memberName: _s(j['member_name']),
        memberEmail: _s(j['member_email']),
        amount: _s(j['amount']),
        shareCapital: _s(j['share_capital']),
        savings: _s(j['savings']),
        unitedTulong: _s(j['united_tulong']),
        paidDate: _s(j['paid_date']),
        paidAt: _s(j['paid_at']),
        weekStart: _s(j['week_start']),
        weekEnd: _s(j['week_end']),
        weekLabel: _s(j['week_label']),
        notes: _o(j['notes']),
        status: _s(j['status']),
        recordedBy: _s(j['recorded_by']),
        recordedByName: _s(j['recorded_by_name']),
        recordedAt: _s(j['recorded_at']),
        voidedBy: _o(j['voided_by']),
        voidedByName: _o(j['voided_by_name']),
        voidedAt: _o(j['voided_at']),
        voidReason: _o(j['void_reason']),
      );
}

class EligibleMemberSummary {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final String? membershipType;
  final String currentWeekLabel;
  final String shareCapitalTotal;
  final String savingsTotal;
  final String unitedTulongTotal;
  final String totalContributed;
  final int paymentsCount;
  final bool paidThisWeek;
  final String? lastPaymentAt;

  const EligibleMemberSummary({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.membershipType,
    required this.currentWeekLabel,
    required this.shareCapitalTotal,
    required this.savingsTotal,
    required this.unitedTulongTotal,
    required this.totalContributed,
    required this.paymentsCount,
    required this.paidThisWeek,
    this.lastPaymentAt,
  });

  factory EligibleMemberSummary.fromJson(Map<String, dynamic> j) =>
      EligibleMemberSummary(
        id: _s(j['id']),
        fullName: _s(j['full_name']),
        email: _s(j['email']),
        role: _s(j['role']),
        membershipType: _o(j['membership_type']),
        currentWeekLabel: _s(j['current_week_label']),
        shareCapitalTotal: _s(j['share_capital_total']),
        savingsTotal: _s(j['savings_total']),
        unitedTulongTotal: _s(j['united_tulong_total']),
        totalContributed: _s(j['total_contributed']),
        paymentsCount: (j['payments_count'] as num?)?.toInt() ?? 0,
        paidThisWeek: j['paid_this_week'] == true,
        lastPaymentAt: _o(j['last_payment_at']),
      );
}

// ============================================================ Member API

Future<ContributionSummary> getMyContributionSummary() async {
  try {
    final res = await dio.get('/contributions/me/summary');
    return ContributionSummary.fromJson(res.data as Map<String, dynamic>);
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<List<ContributionRecord>> listMyContributions() async {
  try {
    final res = await dio.get('/contributions/me');
    final list = res.data as List<dynamic>;
    return list
        .map((e) => ContributionRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<ContributionRecord> getMyContribution(String id) async {
  try {
    final res = await dio.get('/contributions/me/$id');
    return ContributionRecord.fromJson(res.data as Map<String, dynamic>);
  } on DioException catch (e) {
    throw parseError(e);
  }
}

// ============================================================ Finance / Staff API

Future<List<EligibleMemberSummary>> listEligibleMembers({String? search}) async {
  try {
    final res = await dio.get(
      '/contributions/members',
      queryParameters: {
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => EligibleMemberSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<List<ContributionRecord>> listContributions({
  String? memberId,
  String? status,
}) async {
  try {
    final res = await dio.get(
      '/contributions',
      queryParameters: {
        if (memberId != null && memberId.isNotEmpty) 'member_id': memberId,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => ContributionRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<ContributionRecord> recordContribution({
  required String memberId,
  required double amount,
  String? paidDate,
  String? notes,
}) async {
  try {
    final res = await dio.post(
      '/contributions',
      data: {
        'member_id': memberId,
        'amount': amount.toStringAsFixed(2),
        if (paidDate != null && paidDate.isNotEmpty) 'paid_date': paidDate,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return ContributionRecord.fromJson(res.data as Map<String, dynamic>);
  } on DioException catch (e) {
    throw parseError(e);
  }
}

Future<ContributionRecord> voidContribution(String id, String reason) async {
  try {
    final res = await dio.post(
      '/contributions/$id/void',
      data: {'reason': reason.trim()},
    );
    return ContributionRecord.fromJson(res.data as Map<String, dynamic>);
  } on DioException catch (e) {
    throw parseError(e);
  }
}
