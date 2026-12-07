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

class ShareCapitalScreen extends StatefulWidget {
  const ShareCapitalScreen({super.key});

  @override
  State<ShareCapitalScreen> createState() => _ShareCapitalScreenState();
}

class _ShareCapitalScreenState extends State<ShareCapitalScreen> {
  ContributionSummary? _summary;
  List<ContributionRecord> _records = [];
  bool _loading = true;
  Object? _error;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          const FinAppBar(
            title: 'Share Capital',
            subtitle: 'Weekly cooperative contributions & receipts',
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
                  'Share Capital & Weekly Contributions',
                  style: FinText.title,
                ),
                const SizedBox(height: FinSpace.x8),
                Text(
                  'Weekly contributions (₱100.00 – ₱300.00) split across Share Capital (20%), Savings (30%), and United Tulong (50%) are available for active Fully Pledged Members.',
                  style: FinText.body.copyWith(color: FinColors.muted),
                ),
                const SizedBox(height: FinSpace.x12),
                Text(
                  'Once your membership is upgraded to Fully Pledged and your weekly payment is audited by the cashier and posted by Finance, your balances and official digital receipts will appear here.',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x24,
      ),
      children: [
        _heroCard(s),
        const SectionLabel('Fund Breakdown'),
        ListGroup(
          children: [
            _fundRow(
              icon: Icons.pie_chart_outline,
              iconColor: const Color(0xFF4F46E5),
              iconBg: const Color(0xFFEEF2FF),
              title: 'Share Capital (20%)',
              subtitle: 'Your cooperative equity balance',
              amount: s.shareCapitalTotal,
            ),
            _fundRow(
              icon: Icons.savings_outlined,
              iconColor: FinColors.success,
              iconBg: FinColors.successSoft,
              title: 'Savings (30%)',
              subtitle: 'Accumulated weekly savings',
              amount: s.savingsTotal,
            ),
            _fundRow(
              icon: Icons.volunteer_activism_outlined,
              iconColor: const Color(0xFFD97706),
              iconBg: const Color(0xFFFEF6E4),
              title: 'United Tulong (50%)',
              subtitle: 'Mutual aid fund contribution',
              amount: s.unitedTulongTotal,
            ),
          ],
        ),
        const SectionLabel('Weekly Payment Rules'),
        Container(
          padding: const EdgeInsets.all(FinSpace.x16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(FinRadius.group),
            border: Border.all(color: FinColors.border),
          ),
          child: Text(
            'Members choose ₱100.00 – ₱300.00 once per week (Mon–Sun). Payments are physically audited by the cashier and posted by Finance/Microfinance staff to issue your digital receipt.',
            style: FinText.meta,
          ),
        ),
        const SectionLabel('Payment History & Receipts'),
        if (_records.isEmpty)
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
                Text('No contribution receipts yet', style: FinText.rowTitle),
                SizedBox(height: 4),
                Text(
                  'Your weekly receipts will appear here once recorded by Finance.',
                  textAlign: TextAlign.center,
                  style: FinText.meta,
                ),
              ],
            ),
          )
        else
          ListGroup(
            children: [
              for (final r in _records)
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
                      const Icon(Icons.chevron_right, size: 18, color: FinColors.muted),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _heroCard(ContributionSummary s) {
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
              const Text(
                'Share Capital Balance',
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: s.paidThisWeek
                      ? const Color(0x3316A34A)
                      : Colors.white24,
                  borderRadius: BorderRadius.circular(FinRadius.pill),
                  border: Border.all(
                    color: s.paidThisWeek
                        ? const Color(0x804ADE80)
                        : Colors.white30,
                  ),
                ),
                child: Text(
                  s.paidThisWeek ? 'Paid this week' : 'Not yet paid this week',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '₱${formatPeso(s.shareCapitalTotal)}',
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Week: ${s.currentWeekLabel}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
              Text(
                'Total Paid: ₱${formatPeso(s.totalContributed)} (${s.paymentsCount})',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fundRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required String amount,
  }) {
    return ListRow(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: FinText.rowTitle),
                Text(subtitle, style: FinText.meta),
              ],
            ),
          ),
          Text('₱${formatPeso(amount)}', style: FinText.money),
        ],
      ),
    );
  }
}
