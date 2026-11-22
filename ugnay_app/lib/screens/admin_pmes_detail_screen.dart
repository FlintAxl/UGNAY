import 'package:flutter/material.dart';

import '../admin_pmes_api.dart';
import '../api_client.dart';
import '../pmes_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'applicant_detail_screen.dart';

const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _statusLabel(String? status) => switch (status) {
  'APPROVED' => 'Approved',
  'REJECTED' => 'Rejected',
  'SUBMITTED' => 'Submitted',
  _ => status ?? 'Submitted',
};

StatusTone _statusTone(String? status) => switch (status) {
  'APPROVED' => StatusTone.success,
  'REJECTED' => StatusTone.danger,
  _ => StatusTone.info,
};

String _membershipLabel(String? value) => switch (value) {
  'ASSOCIATE' => 'Associate member',
  'FULLY_PLEDGED' => 'Fully pledged member',
  _ => 'Not set',
};

String _dateLabel(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '\u2014';
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return '${_monthsShort[d.month - 1]} ${d.day}, ${d.year}';
}

class AdminPmesDetailScreen extends StatefulWidget {
  final String id;

  const AdminPmesDetailScreen({super.key, required this.id});

  @override
  State<AdminPmesDetailScreen> createState() => _AdminPmesDetailScreenState();
}

class _AdminPmesDetailScreenState extends State<AdminPmesDetailScreen> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x4,
    FinSpace.x16,
    FinSpace.x24,
  );

  late Future<AdminPmesDetail> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = getAdminPmes(widget.id);
  }

  void _retry() => setState(() => _future = getAdminPmes(widget.id));

  Widget _dialog({
    required String title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: FinText.title),
      content: DefaultTextStyle.merge(style: FinText.body, child: content),
      actions: actions,
    );
  }

  Future<void> _message(String title, String text) {
    return showDialog(
      context: context,
      builder: (ctx) => _dialog(
        title: title,
        content: Text(text),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: FinColors.blue),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _approve(PmesApplication a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _dialog(
        title: 'Approve PMES application',
        content: Text(
          'Approve ${a.referenceNo ?? 'this application'}? '
          'The applicant account is still approved separately.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: FinColors.muted),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.blue,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await approveAdminPmes(widget.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PMES application approved.')),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) await _message('Could not approve', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(PmesApplication a) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _PmesRejectDialog(),
    );
    if (reason == null) return;

    setState(() => _busy = true);
    try {
      await rejectAdminPmes(widget.id, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PMES application rejected.')),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) await _message('Could not reject', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _v(String? value) =>
      (value == null || value.trim().isEmpty) ? '\u2014' : value.trim();

  Widget _card(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: FinSpace.x12),
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: FinText.rowTitle),
          const SizedBox(height: FinSpace.x12),
          ...children,
        ],
      ),
    );
  }

  Widget _kv(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: FinSpace.x8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 132, child: Text(label, style: FinText.meta)),
          Expanded(child: Text(_v(value), style: FinText.body)),
        ],
      ),
    );
  }

  Widget _header(AdminPmesDetail detail) {
    final a = detail.application;
    final applicant = detail.applicant;
    final rawName = [
      a.firstName,
      a.lastName,
    ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');
    final accountName = applicant?.fullName.trim() ?? '';
    final name = accountName.isNotEmpty
        ? accountName
        : (rawName.isEmpty ? 'PMES applicant' : rawName);
    return Container(
      margin: const EdgeInsets.only(bottom: FinSpace.x12),
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: FinColors.blueSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.school_outlined,
              size: 24,
              color: FinColors.blue,
            ),
          ),
          const SizedBox(width: FinSpace.x16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: FinText.title),
                const SizedBox(height: FinSpace.x4),
                Text(
                  '${_v(a.referenceNo)} \u00b7 ${_dateLabel(a.scheduleDate)}',
                  style: FinText.meta,
                ),
                const SizedBox(height: FinSpace.x8),
                StatusPill(_statusLabel(a.status), tone: _statusTone(a.status)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _beneficiaries(PmesApplication a) {
    if (a.beneficiaries.isEmpty) {
      return const Text('None listed', style: FinText.meta);
    }
    final rows = <Widget>[];
    for (var i = 0; i < a.beneficiaries.length; i++) {
      final b = a.beneficiaries[i];
      if (i > 0) rows.add(const Hairline());
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: FinSpace.x8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _v(b.name),
                style: FinText.body.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '${_v(b.relationship)} \u00b7 ${_dateLabel(b.birthDate)}',
                style: FinText.meta,
              ),
            ],
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget _education(PmesApplication a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kv(
          'Kolehiyo',
          '${_v(a.education.college.school)} '
              '(${_v(a.education.college.yearGraduated)})',
        ),
        _kv(
          'Bokasyonal',
          '${_v(a.education.vocational.school)} '
              '(${_v(a.education.vocational.yearGraduated)})',
        ),
        _kv(
          'Sekondarya',
          '${_v(a.education.secondary.school)} '
              '(${_v(a.education.secondary.yearGraduated)})',
        ),
        _kv(
          'Elementarya',
          '${_v(a.education.elementary.school)} '
              '(${_v(a.education.elementary.yearGraduated)})',
        ),
      ],
    );
  }

  Widget _actions(PmesApplication a) {
    if (a.status != 'SUBMITTED') return const SizedBox.shrink();
    return _card('Decision', [
      Container(
        padding: const EdgeInsets.all(FinSpace.x12),
        decoration: BoxDecoration(
          color: FinColors.blueSoft,
          borderRadius: BorderRadius.circular(FinRadius.row),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: 16, color: FinColors.blue),
            SizedBox(width: FinSpace.x8),
            Expanded(
              child: Text(
                'Approving PMES does not activate the account. '
                'Approve the applicant account separately.',
                style: FinText.meta,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: FinSpace.x16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy ? null : () => _approve(a),
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.blue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: FinColors.blueSoft,
            disabledForegroundColor: FinColors.faint,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Approve PMES'),
        ),
      ),
      const SizedBox(height: FinSpace.x8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          onPressed: _busy ? null : () => _reject(a),
          style: OutlinedButton.styleFrom(
            foregroundColor: FinColors.danger,
            side: const BorderSide(color: FinColors.danger),
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Reject PMES'),
        ),
      ),
    ]);
  }

  Widget _applicantCard(AdminPmesDetail detail) {
    final applicant = detail.applicant;
    return _card('Applicant account', [
      _kv('Name', applicant?.fullName),
      _kv('Email', applicant?.email),
      _kv('Phone', applicant?.phone),
      _kv('Account status', applicant?.status),
      _kv('Role', applicant?.role),
      _kv('Membership', _membershipLabel(applicant?.membershipType)),
      if (applicant != null) ...[
        const SizedBox(height: FinSpace.x4),
        const Hairline(),
        InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ApplicantDetailScreen(id: applicant.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FinSpace.x12),
            child: Row(
              children: [
                const Icon(
                  Icons.person_outline,
                  size: 18,
                  color: FinColors.blue,
                ),
                const SizedBox(width: FinSpace.x8),
                Expanded(
                  child: Text(
                    'Open applicant account',
                    style: FinText.body.copyWith(
                      color: FinColors.blue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: FinColors.faint,
                ),
              ],
            ),
          ),
        ),
      ],
    ]);
  }

  Widget _signatureCard(PmesApplication a) {
    return _card('Pirma', [
      _kv('Pangalan at Pirma', a.signatureName),
      const SizedBox(height: FinSpace.x4),
      if (a.signatureUrl.isNotEmpty)
        Container(
          width: double.infinity,
          height: 96,
          decoration: BoxDecoration(
            color: FinColors.skeleton,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: FinColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.network(
            a.signatureUrl,
            height: 96,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Text(
                'Signature could not be loaded.',
                style: FinText.meta,
              ),
            ),
          ),
        )
      else
        const Text('No signature on file.', style: FinText.meta),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: FutureBuilder<AdminPmesDetail>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Column(
                children: [
                  FinAppBar(
                    title: 'PMES application',
                    subtitle: 'Loading\u2026',
                  ),
                  Expanded(child: SkeletonList()),
                ],
              );
            }
            if (snapshot.hasError) {
              return Column(
                children: [
                  const FinAppBar(
                    title: 'PMES application',
                    subtitle: 'Could not load',
                  ),
                  Expanded(
                    child: ListView(
                      padding: _pad,
                      children: [
                        EmptyRow(
                          title: 'Could not load PMES application',
                          subtitle: snapshot.error.toString(),
                          action: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: FinColors.blue,
                            ),
                            onPressed: _retry,
                            child: const Text('Retry'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }
            final detail = snapshot.data!;
            final a = detail.application;
            return Column(
              children: [
                FinAppBar(
                  title: 'PMES application',
                  subtitle: _statusLabel(a.status),
                ),
                Expanded(
                  child: ListView(
                    padding: _pad,
                    children: [
                      _header(detail),
                      _card('Application', [
                        _kv('Schedule', a.scheduleDate),
                        _kv('Venue', a.venue),
                        _kv('Submitted', _dateLabel(a.createdAt)),
                        if ((a.rejectionReason ?? '').isNotEmpty)
                          _kv('Rejection reason', a.rejectionReason),
                      ]),
                      _applicantCard(detail),
                      _actions(a),
                      _card('Personal na Impormasyon', [
                        _kv('Uri ng Miyembro', a.membershipCategory),
                        _kv('Apelyido', a.lastName),
                        _kv('Pangalan', a.firstName),
                        _kv('Panggitnang Pangalan', a.middleName),
                        _kv('Tirahan', a.address),
                        _kv('Kapanganakan', _dateLabel(a.birthDate)),
                        _kv('Lugar ng Kapanganakan', a.birthPlace),
                        _kv('Civil Status', a.civilStatus),
                        _kv('Kasarian', a.sex),
                        _kv('Nasyonalidad', a.nationality),
                        _kv('Telepono', a.phone),
                        _kv('Relihiyon', a.religion),
                        _kv('Timbang', a.weight),
                        _kv('Taas', a.height),
                        _kv('Trabaho', a.occupation),
                      ]),
                      _card('Pamilya', [
                        _kv('Ina', a.motherName),
                        _kv('Trabaho ng Ina', a.motherOccupation),
                        _kv('Ama', a.fatherName),
                        _kv('Trabaho ng Ama', a.fatherOccupation),
                        _kv('Asawa', a.spouseName),
                        _kv('Trabaho ng Asawa', a.spouseOccupation),
                      ]),
                      _card('Mga Benepisyaryo', [_beneficiaries(a)]),
                      _card('Pinag-aralan at Paaralan', [_education(a)]),
                      _card('Pagkakakilanlan', [
                        _kv('TIN', a.ids.tin),
                        _kv('PAG-IBIG #', a.ids.pagibig),
                        _kv('SSS #', a.ids.sss),
                        _kv('PHILHEALTH #', a.ids.philhealth),
                        _kv('SENIOR ID #', a.ids.seniorId),
                        _kv('NATIONAL ID', a.ids.nationalId),
                        _kv('IBA PA', a.ids.other),
                      ]),
                      _signatureCard(a),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PmesRejectDialog extends StatefulWidget {
  const _PmesRejectDialog();

  @override
  State<_PmesRejectDialog> createState() => _PmesRejectDialogState();
}

class _PmesRejectDialogState extends State<_PmesRejectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Reject PMES application', style: FinText.title),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _reason,
          maxLines: 3,
          style: FinText.body,
          decoration: InputDecoration(
            labelText: 'Reason (shown to the applicant)',
            labelStyle: FinText.meta,
            filled: true,
            fillColor: FinColors.skeleton,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: FinColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: FinColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: FinColors.blue),
            ),
          ),
          validator: (v) => (v == null || v.trim().length < 3)
              ? 'Enter a reason (min 3 characters)'
              : null,
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: FinColors.muted),
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _reason.text.trim());
            }
          },
          child: const Text('Reject'),
        ),
      ],
    );
  }
}
