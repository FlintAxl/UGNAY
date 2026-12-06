import 'dart:async';

import 'package:flutter/material.dart';

import '../contributions_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../widgets/app_footer.dart';
import 'contribution_receipt_screen.dart';
import 'home_screen.dart' show logout;

const _months = [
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

String _fmtDate(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class FinanceContributionsScreen extends StatefulWidget {
  final String fullName;
  final String role;
  final bool isRootDashboard;

  const FinanceContributionsScreen({
    super.key,
    required this.fullName,
    required this.role,
    this.isRootDashboard = false,
  });

  @override
  State<FinanceContributionsScreen> createState() =>
      _FinanceContributionsScreenState();
}

class _FinanceContributionsScreenState
    extends State<FinanceContributionsScreen> {
  int _tabIndex = 0;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  List<EligibleMemberSummary> _members = [];
  bool _membersLoading = true;
  Object? _membersError;
  String _memberFilter = 'ALL'; // ALL | UNPAID | PAID

  List<ContributionRecord> _receipts = [];
  bool _receiptsLoading = true;
  Object? _receiptsError;
  String _receiptStatusFilter = ''; // '' | POSTED | VOIDED

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() => Future.wait([_loadMembers(), _loadReceipts()]);

  Future<void> _loadMembers() async {
    setState(() {
      if (_members.isEmpty) _membersLoading = true;
      _membersError = null;
    });
    try {
      final list = await listEligibleMembers(search: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        _members = list;
        _membersLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _membersError = e;
        _membersLoading = false;
      });
    }
  }

  Future<void> _loadReceipts() async {
    setState(() {
      if (_receipts.isEmpty) _receiptsLoading = true;
      _receiptsError = null;
    });
    try {
      final list = await listContributions(
        status: _receiptStatusFilter.isEmpty ? null : _receiptStatusFilter,
      );
      if (!mounted) return;
      setState(() {
        _receipts = list;
        _receiptsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _receiptsError = e;
        _receiptsLoading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _loadMembers);
  }

  List<EligibleMemberSummary> get _filteredMembers {
    return switch (_memberFilter) {
      'UNPAID' => _members.where((m) => !m.paidThisWeek).toList(),
      'PAID' => _members.where((m) => m.paidThisWeek).toList(),
      _ => _members,
    };
  }

  Future<void> _openRecordSheet(EligibleMemberSummary member) async {
    final created = await showModalBottomSheet<ContributionRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RecordContributionSheet(member: member),
    );
    if (created == null || !mounted) return;
    await _loadAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Recorded ${created.receiptNo} (₱${formatPeso(created.amount)})'),
        action: SnackBarAction(
          label: 'Receipt',
          onPressed: () => _openReceipt(created),
        ),
      ),
    );
  }

  Future<void> _openReceipt(ContributionRecord record) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ContributionReceiptScreen(
          record: record,
          canVoid: true,
        ),
      ),
    );
    if (changed == true && mounted) {
      await _loadAll();
    }
  }

  String get _roleLabel => switch (widget.role) {
        'microfinance' => 'Microfinance Officer',
        'savings' => 'Savings / Cashier Desk',
        _ => 'Administrator',
      };

  @override
  Widget build(BuildContext context) {
    final paidCount = _members.where((m) => m.paidThisWeek).length;
    return Scaffold(
      backgroundColor: FinColors.page,
      bottomNavigationBar: widget.isRootDashboard
          ? const AppFooter(current: AppFooterTab.dashboard)
          : null,
      body: Column(
        children: [
          if (widget.isRootDashboard)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x8,
                  FinSpace.x16,
                  0,
                ),
                child: _StaffHeroCard(
                  fullName: widget.fullName,
                  roleLabel: _roleLabel,
                  paidCount: paidCount,
                  totalMembers: _members.length,
                  onLogout: () => logout(context),
                ),
              ),
            )
          else
            const FinAppBar(
              title: 'Weekly Contributions',
              subtitle: 'Record audited payments & manage receipts',
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FinSpace.x16,
              FinSpace.x12,
              FinSpace.x16,
              FinSpace.x4,
            ),
            child: FinSegmentedToggle<int>(
              compact: true,
              options: const [
                (
                  value: 0,
                  label: 'Members',
                  icon: Icons.people_outline,
                ),
                (
                  value: 1,
                  label: 'Receipts',
                  icon: Icons.receipt_long_outlined,
                ),
              ],
              selected: _tabIndex,
              onSelected: (index) => setState(() => _tabIndex = index),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tabIndex,
              children: [
                _buildMembersTab(),
                _buildReceiptsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersTab() {
    final filtered = _filteredMembers;
    return RefreshIndicator(
      onRefresh: _loadMembers,
      color: FinColors.blue,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x16,
          FinSpace.x8,
          FinSpace.x16,
          FinSpace.x24,
        ),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search fully pledged member…',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _loadMembers();
                      },
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: FinSpace.x12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
            ),
          ),
          const SizedBox(height: FinSpace.x12),
          Wrap(
            spacing: FinSpace.x8,
            children: [
              for (final (value, label) in const [
                ('ALL', 'All'),
                ('UNPAID', 'Unpaid this week'),
                ('PAID', 'Paid this week'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _memberFilter == value,
                  onSelected: (_) => setState(() => _memberFilter = value),
                  selectedColor: FinColors.blueSoft,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _memberFilter == value
                        ? FinColors.blue
                        : FinColors.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          if (_membersLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_membersError != null && _members.isEmpty)
            _errorBox(_membersError!, _loadMembers)
          else if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(FinSpace.x24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(FinRadius.group),
                border: Border.all(color: FinColors.border),
              ),
              child: const Column(
                children: [
                  Icon(Icons.people_outline, size: 36, color: FinColors.faint),
                  SizedBox(height: FinSpace.x8),
                  Text('No matching members', style: FinText.rowTitle),
                  SizedBox(height: 4),
                  Text(
                    'Only active Fully Pledged members appear here.',
                    textAlign: TextAlign.center,
                    style: FinText.meta,
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (final m in filtered) ...[
                  _memberCard(m),
                  const SizedBox(height: FinSpace.x12),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _memberCard(EligibleMemberSummary m) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.fullName, style: FinText.rowTitle),
                    const SizedBox(height: 2),
                    Text(m.email, style: FinText.meta),
                  ],
                ),
              ),
              StatusPill(
                m.paidThisWeek ? 'Paid this week' : 'Unpaid',
                tone: m.paidThisWeek ? StatusTone.success : StatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          Row(
            children: [
              _miniFund('Share Capital', m.shareCapitalTotal),
              _miniFund('Savings', m.savingsTotal),
              _miniFund('United Tulong', m.unitedTulongTotal),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${m.paymentsCount} payment${m.paymentsCount == 1 ? '' : 's'} • Total ₱${formatPeso(m.totalContributed)}',
                  style: FinText.meta,
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openRecordSheet(m),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Record Payment'),
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniFund(String label, String amount) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: FinColors.muted)),
          const SizedBox(height: 2),
          Text(
            '₱${formatPeso(amount)}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: FinColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptsTab() {
    return RefreshIndicator(
      onRefresh: _loadReceipts,
      color: FinColors.blue,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x16,
          FinSpace.x8,
          FinSpace.x16,
          FinSpace.x24,
        ),
        children: [
          Wrap(
            spacing: FinSpace.x8,
            children: [
              for (final (value, label) in const [
                ('', 'All'),
                ('POSTED', 'Posted'),
                ('VOIDED', 'Voided'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _receiptStatusFilter == value,
                  onSelected: (_) {
                    setState(() => _receiptStatusFilter = value);
                    _loadReceipts();
                  },
                  selectedColor: FinColors.blueSoft,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _receiptStatusFilter == value
                        ? FinColors.blue
                        : FinColors.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          if (_receiptsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_receiptsError != null && _receipts.isEmpty)
            _errorBox(_receiptsError!, _loadReceipts)
          else if (_receipts.isEmpty)
            Container(
              padding: const EdgeInsets.all(FinSpace.x24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(FinRadius.group),
                border: Border.all(color: FinColors.border),
              ),
              child: const Column(
                children: [
                  Icon(Icons.receipt_long_outlined, size: 36, color: FinColors.faint),
                  SizedBox(height: FinSpace.x8),
                  Text('No receipts found', style: FinText.rowTitle),
                ],
              ),
            )
          else
            ListGroup(
              children: [
                for (final r in _receipts)
                  ListRow(
                    onTap: () => _openReceipt(r),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: r.isVoided
                                ? FinColors.dangerSoft
                                : FinColors.blueSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.receipt_long_outlined,
                            size: 20,
                            color: r.isVoided ? FinColors.danger : FinColors.blue,
                          ),
                        ),
                        const SizedBox(width: FinSpace.x12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      r.memberName,
                                      overflow: TextOverflow.ellipsis,
                                      style: FinText.rowTitle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusPill(
                                    r.isVoided ? 'Voided' : 'Posted',
                                    tone: r.isVoided
                                        ? StatusTone.danger
                                        : StatusTone.success,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${r.receiptNo} • ${_fmtDate(r.paidDate)}',
                                style: FinText.meta,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: FinSpace.x8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '₱${formatPeso(r.amount)}',
                              style: FinText.money.copyWith(
                                color: r.isVoided
                                    ? FinColors.muted
                                    : FinColors.ink,
                                decoration: r.isVoided
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            Text(
                              'SC ₱${formatPeso(r.shareCapital)}',
                              style: FinText.meta,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _errorBox(Object err, VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Column(
        children: [
          Text(err.toString(), textAlign: TextAlign.center, style: FinText.body),
          const SizedBox(height: FinSpace.x12),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _StaffHeroCard extends StatelessWidget {
  final String fullName;
  final String roleLabel;
  final int paidCount;
  final int totalMembers;
  final VoidCallback onLogout;

  const _StaffHeroCard({
    required this.fullName,
    required this.roleLabel,
    required this.paidCount,
    required this.totalMembers,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: FinColors.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      roleLabel,
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fullName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white24,
                shape: const CircleBorder(
                  side: BorderSide(color: Colors.white30),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onLogout,
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
                      child: Icon(Icons.logout, size: 18, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          Text(
            '$paidCount / $totalMembers Fully Pledged Paid This Week',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordContributionSheet extends StatefulWidget {
  final EligibleMemberSummary member;

  const _RecordContributionSheet({required this.member});

  @override
  State<_RecordContributionSheet> createState() =>
      _RecordContributionSheetState();
}

class _RecordContributionSheetState extends State<_RecordContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController(text: '100');
  final _notesCtrl = TextEditingController();
  DateTime _paidDate = DateTime.now();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double? get _parsedAmount {
    final val = double.tryParse(_amountCtrl.text.trim());
    if (val == null || val < 100 || val > 300) return null;
    return val;
  }

  // Integer centavo math avoids floating-point rounding drift and matches Python's half-up split.
  ({int total, int sc, int sav, int ut})? get _splitCentavos {
    final amount = _parsedAmount;
    if (amount == null) return null;
    final total = (amount * 100).round();
    final sc = (total * 20 + 50) ~/ 100;
    final sav = (total * 30 + 50) ~/ 100;
    final ut = total - sc - sav;
    return (total: total, sc: sc, sav: sav, ut: ut);
  }

  String _fmtCents(int cents) => (cents / 100).toStringAsFixed(2);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidDate,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _paidDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = _parsedAmount;
    if (amount == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final created = await recordContribution(
        memberId: widget.member.id,
        amount: amount,
        paidDate: _isoDate(_paidDate),
        notes: _notesCtrl.text,
      );
      if (!mounted) return;
      Navigator.pop(context, created);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final split = _splitCentavos;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          FinSpace.x20,
          FinSpace.x12,
          FinSpace.x20,
          FinSpace.x20 + bottomInset,
        ),
        child: Form(
          key: _formKey,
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
              const SizedBox(height: FinSpace.x16),
              const Text('Record Weekly Contribution', style: FinText.title),
              const SizedBox(height: 4),
              Text(
                '${widget.member.fullName} • ${widget.member.email}',
                style: FinText.meta,
              ),
              const SizedBox(height: FinSpace.x16),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(FinSpace.x12),
                  decoration: BoxDecoration(
                    color: FinColors.dangerSoft,
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: FinColors.danger,
                    ),
                  ),
                ),
                const SizedBox(height: FinSpace.x12),
              ],
              Wrap(
                spacing: FinSpace.x8,
                runSpacing: FinSpace.x8,
                children: [
                  for (final preset in const [100, 150, 200, 250, 300])
                    ChoiceChip(
                      label: Text('₱$preset'),
                      selected: _amountCtrl.text.trim() == '$preset',
                      onSelected: (_) => setState(() {
                        _amountCtrl.text = '$preset';
                      }),
                      selectedColor: FinColors.blueSoft,
                    ),
                ],
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Weekly Amount (₱100 – ₱300)',
                  prefixText: '₱ ',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                validator: (v) {
                  final parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null) return 'Enter a valid amount';
                  if (parsed < 100 || parsed > 300) {
                    return 'Amount must be between ₱100.00 and ₱300.00';
                  }
                  return null;
                },
              ),
              const SizedBox(height: FinSpace.x12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(FinRadius.row),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Payment Date',
                    suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(FinRadius.row),
                    ),
                  ),
                  child: Text(_fmtDate(_isoDate(_paidDate)), style: FinText.body),
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'Audited by cashier',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
              ),
              if (split != null) ...[
                const SizedBox(height: FinSpace.x16),
                Container(
                  padding: const EdgeInsets.all(FinSpace.x12),
                  decoration: BoxDecoration(
                    color: FinColors.blueSoft,
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AUTOMATIC SPLIT PREVIEW',
                        style: FinText.label,
                      ),
                      const SizedBox(height: FinSpace.x8),
                      _previewRow('Share Capital (20%)', _fmtCents(split.sc)),
                      _previewRow('Savings (30%)', _fmtCents(split.sav)),
                      _previewRow('United Tulong (50%)', _fmtCents(split.ut)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: FinSpace.x20),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Post Payment & Issue Receipt',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _previewRow(String label, String formatted) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: FinText.meta.copyWith(color: FinColors.ink)),
          Text(
            '₱$formatted',
            style: FinText.body.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
