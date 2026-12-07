import 'package:flutter/material.dart';

import '../api_client.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

const _assignableRoles = [
  'member',
  'logistics',
  'production',
  'marketing',
  'microfinance',
  'savings',
];

const _membershipTypes = ['ASSOCIATE', 'FULLY_PLEDGED'];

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

String _membershipLabel(String? value) => switch (value) {
  'ASSOCIATE' => 'Associate member',
  'FULLY_PLEDGED' => 'Fully pledged member',
  _ => 'Not set',
};

String _membershipShort(String? value) => switch (value) {
  'ASSOCIATE' => 'Associate',
  'FULLY_PLEDGED' => 'Fully pledged',
  _ => 'Not set',
};

String _roleLabel(String value) {
  if (value.isEmpty) return 'Unassigned';
  final lower = value.toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

String _statusLabel(String status) => switch (status) {
  'PENDING' => 'Pending review',
  'ACTIVE' => 'Active member',
  'REJECTED' => 'Rejected application',
  _ => status,
};

String _statusPillLabel(String status) => switch (status) {
  'PENDING' => 'Pending',
  'ACTIVE' => 'Active',
  'REJECTED' => 'Rejected',
  _ => status,
};

StatusTone _statusTone(String status) => switch (status) {
  'ACTIVE' => StatusTone.success,
  'REJECTED' => StatusTone.danger,
  _ => StatusTone.info,
};

StatusTone _membershipTone(String? value) =>
    value == 'FULLY_PLEDGED' ? StatusTone.info : StatusTone.neutral;

String _ocrMatchLabel(String status) => switch (status) {
  'MATCH' => 'Matched',
  'PARTIAL' => 'Partial match',
  'MISMATCH' => 'Mismatch',
  _ => 'Not scanned',
};

StatusTone _ocrMatchTone(String status) => switch (status) {
  'MATCH' => StatusTone.success,
  'PARTIAL' => StatusTone.info,
  'MISMATCH' => StatusTone.danger,
  _ => StatusTone.neutral,
};

String _dateLabel(String raw) {
  final d = DateTime.tryParse(raw);
  if (d == null) return raw.isEmpty ? '\u2014' : raw;
  return '${_monthsShort[d.month - 1]} ${d.day}, ${d.year}';
}

String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.substring(0, 1);
  final last = parts.length > 1 ? parts.last.substring(0, 1) : '';
  return (first + last).toUpperCase();
}

class ApplicantDetailScreen extends StatefulWidget {
  final String id;

  const ApplicantDetailScreen({super.key, required this.id});

  @override
  State<ApplicantDetailScreen> createState() => _ApplicantDetailScreenState();
}

class _ApplicantDetailScreenState extends State<ApplicantDetailScreen> {
  late Future<Applicant> _future;
  String? _role;
  String _membershipType = 'ASSOCIATE';
  bool _busy = false;
  bool _showRawOcr = false;

  @override
  void initState() {
    super.initState();
    _future = getApplicant(widget.id);
  }

  void _retry() => setState(() => _future = getApplicant(widget.id));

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

  Future<void> _approve(Applicant a) async {
    final role = _role;
    if (role == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Choose a role first.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _dialog(
        title: 'Approve applicant',
        content: Text(
          'Approve ${a.fullName} as ${_roleLabel(role)} '
          '(${_membershipLabel(_membershipType).toLowerCase()})?',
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
      await approveApplicant(a.id, role, membershipType: _membershipType);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${a.fullName} approved as ${_roleLabel(role)}'),
        ),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) await _message('Could not approve', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updateMembership(Applicant a, String value) async {
    if (value == a.membershipType) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _dialog(
        title: 'Update membership type',
        content: Text(
          'Change ${a.fullName} to ${_membershipLabel(value).toLowerCase()}?',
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
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await updateMembershipType(a.id, value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Membership type updated to ${_membershipLabel(value)}',
          ),
        ),
      );
      _retry();
    } on ApiException catch (e) {
      if (mounted) await _message('Could not update membership', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(Applicant a) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (reason == null) return;

    setState(() => _busy = true);
    try {
      await rejectApplicant(a.id, reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${a.fullName} rejected')));
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) await _message('Could not reject', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _zoom(String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(8),
        child: InteractiveViewer(child: Image.network(url)),
      ),
    );
  }

  Future<String?> _pick({
    required String title,
    required List<String> options,
    required String? selected,
    required String Function(String) label,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          FinSpace.x20,
          FinSpace.x12,
          FinSpace.x20,
          FinSpace.x20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: FinColors.border,
                    borderRadius: BorderRadius.circular(FinRadius.pill),
                  ),
                ),
              ),
              const SizedBox(height: FinSpace.x20),
              Text(title, style: FinText.title),
              const SizedBox(height: FinSpace.x12),
              ListGroup(
                children: [
                  for (final option in options)
                    ListRow(
                      onTap: () => Navigator.pop(sheetContext, option),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(label(option), style: FinText.body),
                          ),
                          if (option == selected)
                            const Icon(
                              Icons.check,
                              size: 18,
                              color: FinColors.blue,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickRole() async {
    final value = await _pick(
      title: 'Assigned role',
      options: _assignableRoles,
      selected: _role,
      label: _roleLabel,
    );
    if (value != null && mounted) setState(() => _role = value);
  }

  Future<void> _pickMembership() async {
    final value = await _pick(
      title: 'Membership type',
      options: _membershipTypes,
      selected: _membershipType,
      label: _membershipLabel,
    );
    if (value != null && mounted) setState(() => _membershipType = value);
  }

  Future<void> _pickActiveMembership(Applicant a) async {
    final value = await _pick(
      title: 'Membership type',
      options: _membershipTypes,
      selected: a.membershipType,
      label: _membershipLabel,
    );
    if (value == null || value == a.membershipType || !mounted) return;
    await _updateMembership(a, value);
  }

  Widget _photo(String label, String? url) {
    Widget content;
    if (url == null) {
      content = const Center(child: Text('No photo', style: FinText.meta));
    } else {
      content = Image.network(
        url,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: FinColors.blue,
                  ),
                ),
              ),
        errorBuilder: (context, error, stack) => const Center(
          child: Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Could not load photo',
              textAlign: TextAlign.center,
              style: FinText.meta,
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: FinText.label),
        const SizedBox(height: FinSpace.x8),
        Container(
          decoration: BoxDecoration(
            color: FinColors.skeleton,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: FinColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 1,
            child: InkWell(
              onTap: url == null ? null : () => _zoom(url),
              child: content,
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return ListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: FinColors.blueSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: FinColors.blue),
          ),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: FinText.label),
                const SizedBox(height: 2),
                Text(value, style: FinText.body),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectorRow({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListRow(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: FinText.label),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: FinText.body.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const Icon(Icons.expand_more, size: 18, color: FinColors.faint),
        ],
      ),
    );
  }

  Widget _identity(Applicant a) {
    return ListGroup(
      children: [
        ListRow(
          padding: const EdgeInsets.all(FinSpace.x16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: FinColors.blueSoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  _initials(a.fullName),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: FinColors.blue,
                  ),
                ),
              ),
              const SizedBox(width: FinSpace.x16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.fullName, style: FinText.title),
                    const SizedBox(height: FinSpace.x8),
                    Wrap(
                      spacing: FinSpace.x8,
                      runSpacing: FinSpace.x8,
                      children: [
                        StatusPill(
                          _statusPillLabel(a.status),
                          tone: _statusTone(a.status),
                        ),
                        if (a.role.isNotEmpty && a.role != 'UNASSIGNED')
                          StatusPill(_roleLabel(a.role)),
                        if (a.membershipType != null)
                          StatusPill(
                            _membershipShort(a.membershipType),
                            tone: _membershipTone(a.membershipType),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rejectionNotice(Applicant a) {
    final reason = (a.rejectionReason ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: FinColors.dangerSoft,
        borderRadius: BorderRadius.circular(FinRadius.group),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: FinColors.danger),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Rejected',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: FinColors.danger,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  reason.isEmpty ? 'No reason given' : reason,
                  style: FinText.body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pendingActions(Applicant a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Decision'),
        ListGroup(
          children: [
            _selectorRow(
              label: 'Assigned role',
              value: _role == null ? 'Choose a role' : _roleLabel(_role!),
              onTap: _pickRole,
            ),
            _selectorRow(
              label: 'Membership type',
              value: _membershipLabel(_membershipType),
              onTap: _pickMembership,
            ),
          ],
        ),
        const SizedBox(height: FinSpace.x16),
        FilledButton(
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
          child: const Text('Approve applicant'),
        ),
        const SizedBox(height: FinSpace.x8),
        OutlinedButton(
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
          child: const Text('Reject application'),
        ),
      ],
    );
  }

  Widget _activeMembership(Applicant a) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Membership'),
        ListGroup(
          children: [
            _selectorRow(
              label: 'Membership type',
              value: _membershipLabel(a.membershipType),
              onTap: () => _pickActiveMembership(a),
            ),
          ],
        ),
        const SizedBox(height: FinSpace.x8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: FinSpace.x4),
          child: Text('Changes take effect immediately.', style: FinText.meta),
        ),
      ],
    );
  }

  Widget _idOcrSection(Applicant a) {
    final ocr = a.idOcr;
    if (ocr == null) return const SizedBox.shrink();
    final raw = (ocr.rawText ?? '').trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('ID OCR check'),
        ListGroup(
          children: [
            ListRow(
              child: Wrap(
                spacing: FinSpace.x8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Text('Name verification', style: FinText.body),
                  StatusPill(
                    _ocrMatchLabel(ocr.nameMatchStatus),
                    tone: _ocrMatchTone(ocr.nameMatchStatus),
                  ),
                ],
              ),
            ),
            _detailRow(
              Icons.badge_outlined,
              'Detected ID',
              (ocr.detectedIdType == null || ocr.detectedIdType!.trim().isEmpty)
                  ? 'Unrecognized ID'
                  : ocr.detectedIdType!,
            ),
            _detailRow(
              Icons.person_search_outlined,
              'OCR Name',
              (ocr.extractedName == null || ocr.extractedName!.trim().isEmpty)
                  ? 'Not extracted'
                  : ocr.extractedName!,
            ),
            _detailRow(
              Icons.location_on_outlined,
              'OCR Address',
              (ocr.extractedAddress == null ||
                      ocr.extractedAddress!.trim().isEmpty)
                  ? 'Not extracted'
                  : ocr.extractedAddress!,
            ),
            if (raw.isNotEmpty)
              ListRow(
                onTap: () => setState(() => _showRawOcr = !_showRawOcr),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _showRawOcr
                                ? 'Hide raw OCR text'
                                : 'Show raw OCR text',
                            style: FinText.body.copyWith(
                              color: FinColors.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          _showRawOcr ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: FinColors.blue,
                        ),
                      ],
                    ),
                    if (_showRawOcr) ...[
                      const SizedBox(height: FinSpace.x8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(FinSpace.x12),
                        decoration: BoxDecoration(
                          color: FinColors.skeleton,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: FinColors.border),
                        ),
                        child: Text(raw, style: FinText.meta),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _content(Applicant a) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        FinSpace.x16,
        FinSpace.x4,
        FinSpace.x16,
        FinSpace.x24,
      ),
      children: [
        _identity(a),
        const SectionLabel('Identity photos'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _photo('ID photo', a.idPhotoUrl)),
            const SizedBox(width: FinSpace.x12),
            Expanded(child: _photo('Face photo', a.facePhotoUrl)),
          ],
        ),
        if (a.idOcr != null) _idOcrSection(a),
        if (a.status == 'REJECTED') ...[
          const SizedBox(height: FinSpace.x16),
          _rejectionNotice(a),
        ],
        if (a.status == 'PENDING') ...[
          const SizedBox(height: FinSpace.x4),
          _pendingActions(a),
        ],
        if (a.status == 'ACTIVE') ...[
          const SizedBox(height: FinSpace.x4),
          _activeMembership(a),
        ],
        const SectionLabel('Details'),
        ListGroup(
          children: [
            _detailRow(Icons.email_outlined, 'Email', a.email),
            _detailRow(
              Icons.phone_outlined,
              'Phone',
              a.phone.isEmpty ? '\u2014' : a.phone,
            ),
            _detailRow(
              Icons.home_outlined,
              'Address',
              (a.address == null || a.address!.isEmpty) ? '\u2014' : a.address!,
            ),
            _detailRow(
              Icons.event_outlined,
              'Applied',
              _dateLabel(a.createdAt),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: FutureBuilder<Applicant>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Column(
                children: [
                  FinAppBar(title: 'Applicant', subtitle: 'Loading\u2026'),
                  Expanded(child: SkeletonList()),
                ],
              );
            }
            if (snapshot.hasError) {
              return Column(
                children: [
                  const FinAppBar(
                    title: 'Applicant',
                    subtitle: 'Could not load',
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        FinSpace.x16,
                        FinSpace.x4,
                        FinSpace.x16,
                        FinSpace.x24,
                      ),
                      children: [
                        EmptyRow(
                          title: 'Could not load applicant',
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
            final a = snapshot.data!;
            return Column(
              children: [
                FinAppBar(title: 'Applicant', subtitle: _statusLabel(a.status)),
                Expanded(child: _content(a)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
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
      title: const Text('Reject applicant', style: FinText.title),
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
