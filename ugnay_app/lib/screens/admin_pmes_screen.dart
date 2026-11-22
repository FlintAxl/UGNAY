import 'package:flutter/material.dart';

import '../admin_pmes_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'admin_pmes_detail_screen.dart';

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

const _filters = ['Submitted', 'Approved', 'Rejected'];

String _statusForFilter(String filter) => switch (filter) {
  'Approved' => 'APPROVED',
  'Rejected' => 'REJECTED',
  _ => 'SUBMITTED',
};

String _statusLabel(String status) => switch (status) {
  'APPROVED' => 'Approved',
  'REJECTED' => 'Rejected',
  'SUBMITTED' => 'Submitted',
  _ => status,
};

StatusTone _statusTone(String status) => switch (status) {
  'APPROVED' => StatusTone.success,
  'REJECTED' => StatusTone.danger,
  _ => StatusTone.info,
};

String _dateLabel(String raw) {
  if (raw.isEmpty) return 'Date to be announced';
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return '${_monthsShort[d.month - 1]} ${d.day}, ${d.year}';
}

class AdminPmesScreen extends StatefulWidget {
  const AdminPmesScreen({super.key});

  @override
  State<AdminPmesScreen> createState() => _AdminPmesScreenState();
}

class _AdminPmesScreenState extends State<AdminPmesScreen> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x4,
    FinSpace.x16,
    FinSpace.x24,
  );

  String _filter = 'Submitted';
  List<AdminPmesSummary>? _items;
  Object? _error;
  bool _loading = true;

  String get _status => _statusForFilter(_filter);

  String get _emptyTitle => switch (_status) {
    'APPROVED' => 'No approved PMES applications',
    'REJECTED' => 'No rejected PMES applications',
    _ => 'No submitted PMES applications',
  };

  String get _emptySubtitle => switch (_status) {
    'APPROVED' => 'Approved PMES applications will appear here.',
    'REJECTED' => 'Rejected PMES applications will appear here.',
    _ => 'Applications awaiting review will appear here.',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final status = _status;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await listAdminPmes(status);
      if (!mounted || status != _status) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || status != _status) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _refresh() async {
    final status = _status;
    try {
      final items = await listAdminPmes(status);
      if (!mounted || status != _status) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted || status != _status) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _select(String filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    _load();
  }

  Future<void> _open(AdminPmesSummary a) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminPmesDetailScreen(id: a.id)),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final count = _items?.length ?? 0;
    final subtitle = _loading
        ? 'Loading\u2026'
        : _error != null
        ? 'Could not load'
        : '$count ${count == 1 ? 'application' : 'applications'}';
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: Column(
          children: [
            FinAppBar(
              title: 'PMES applications',
              subtitle: subtitle,
              bottom: FinFilterBar(
                options: _filters,
                selected: _filter,
                onSelected: _select,
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const SkeletonList();

    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: 'Could not load PMES applications',
              subtitle: _error.toString(),
              action: TextButton(
                style: TextButton.styleFrom(foregroundColor: FinColors.blue),
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ),
          ],
        ),
      );
    }

    final items = _items ?? const <AdminPmesSummary>[];
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [EmptyRow(title: _emptyTitle, subtitle: _emptySubtitle)],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: FinColors.blue,
      child: ListView(
        padding: _pad,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ListGroup(children: [for (final a in items) _row(a)]),
        ],
      ),
    );
  }

  Widget _row(AdminPmesSummary a) {
    final name = (a.fullName == null || a.fullName!.trim().isEmpty)
        ? a.email
        : a.fullName!.trim();
    final reference = (a.referenceNo == null || a.referenceNo!.trim().isEmpty)
        ? 'No reference'
        : a.referenceNo!.trim();

    return ListRow(
      onTap: () => _open(a),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(reference, style: FinText.label),
                const SizedBox(height: 3),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  'Schedule \u00b7 ${_dateLabel(a.scheduleDate)}',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          StatusPill(_statusLabel(a.status), tone: _statusTone(a.status)),
        ],
      ),
    );
  }
}
