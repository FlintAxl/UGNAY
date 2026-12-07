import 'package:flutter/material.dart';

import '../contributions_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'contribution_receipt_screen.dart';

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

class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key});

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  ContributionSummary? _summary;
  List<ContributionRecord> _records = [];
  bool _loading = true;
  Object? _error;
  String _filter = 'ALL'; // ALL | POSTED | VOIDED

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      if (_summary == null) _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        getMyContributionSummary(),
        listMyContributions(),
      ]);
      if (!mounted) return;
      setState(() {
        _summary = results[0] as ContributionSummary;
        _records = results[1] as List<ContributionRecord>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  List<ContributionRecord> get _filteredRecords {
    return switch (_filter) {
      'POSTED' => _records.where((r) => !r.isVoided).toList(),
      'VOIDED' => _records.where((r) => r.isVoided).toList(),
      _ => _records,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          const FinAppBar(
            title: 'Payment History',
            subtitle: 'Your weekly contribution receipts',
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: FinColors.blue,
              child: _buildBody(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _summary == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FinSpace.x24),
        children: [
          const SizedBox(height: 60),
          Icon(Icons.error_outline, size: 42, color: FinColors.muted),
          const SizedBox(height: FinSpace.x12),
          Text(
            _error.toString(),
            textAlign: TextAlign.center,
            style: FinText.body,
          ),
          const SizedBox(height: FinSpace.x16),
          Center(
            child: FilledButton(
              onPressed: _load,
              child: const Text('Retry'),
            ),
          ),
        ],
      );
    }

    final s = _summary!;
    if (!s.eligible) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FinSpace.x16),
        children: [
          Container(
            padding: const EdgeInsets.all(FinSpace.x20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(FinRadius.group),
              border: Border.all(color: FinColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StatusPill('Fully Pledged Only', tone: StatusTone.info),
                const SizedBox(height: FinSpace.x12),
                const Text(
                  'Weekly Contribution Receipts',
                  style: FinText.title,
                ),
                const SizedBox(height: FinSpace.x8),
                Text(
                  'Weekly contribution receipts are available for active Fully Pledged Members.',
                  style: FinText.body.copyWith(color: FinColors.muted),
                ),
                const SizedBox(height: FinSpace.x12),
                Text(
                  'Once your membership is upgraded to Fully Pledged and your weekly payments are posted by Finance, all your official digital receipts will appear here.',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final filtered = _filteredRecords;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x24,
      ),
      children: [
        _summaryCard(s),
        const SizedBox(height: FinSpace.x16),
        Wrap(
          spacing: FinSpace.x8,
          children: [
            for (final (value, label) in const [
              ('ALL', 'All'),
              ('POSTED', 'Posted'),
              ('VOIDED', 'Voided'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _filter == value,
                onSelected: (_) => setState(() => _filter = value),
                selectedColor: FinColors.blueSoft,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _filter == value ? FinColors.blue : FinColors.muted,
                ),
              ),
          ],
        ),
        const SectionLabel('Receipts'),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(FinSpace.x24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(FinRadius.group),
              border: Border.all(color: FinColors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 36,
                  color: FinColors.faint,
                ),
                const SizedBox(height: FinSpace.x8),
                Text(
                  _records.isEmpty
                      ? 'No contribution receipts yet'
                      : 'No matching receipts',
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  _records.isEmpty
                      ? 'Your official digital receipts will appear here once posted by Finance.'
                      : 'Try selecting a different filter above.',
                  textAlign: TextAlign.center,
                  style: FinText.meta,
                ),
              ],
            ),
          )
        else
          ListGroup(
            children: [
              for (final r in filtered)
                ListRow(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ContributionReceiptScreen(record: r),
                      ),
                    );
                  },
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
                            Wrap(
                              spacing: FinSpace.x8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(r.receiptNo, style: FinText.rowTitle),
                                if (r.isVoided)
                                  const StatusPill(
                                    'Voided',
                                    tone: StatusTone.danger,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_fmtDate(r.paidDate)} • ${r.weekLabel}',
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
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: FinColors.muted,
                      ),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _summaryCard(ContributionSummary s) {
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TOTAL CONTRIBUTED', style: FinText.label),
                    const SizedBox(height: 4),
                    Text(
                      '₱${formatPeso(s.totalContributed)}',
                      style: FinText.numeral,
                    ),
                  ],
                ),
              ),
              StatusPill(
                s.paidThisWeek ? 'Paid this week' : 'Not yet paid',
                tone: s.paidThisWeek ? StatusTone.success : StatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          const Hairline(),
          const SizedBox(height: FinSpace.x12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Week: ${s.currentWeekLabel}',
                style: FinText.meta,
              ),
              Text(
                '${s.paymentsCount} posted receipt${s.paymentsCount == 1 ? '' : 's'}',
                style: FinText.meta.copyWith(
                  fontWeight: FontWeight.w600,
                  color: FinColors.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
