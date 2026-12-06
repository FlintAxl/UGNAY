import 'package:flutter/material.dart';

import '../api_client.dart';
import '../contributions_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'home_screen.dart' show membershipTypeLabel;
import 'pmes_info_screen.dart';
import 'pmes_seminars_screen.dart';
import 'share_capital_screen.dart';

class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});

  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  CurrentUserProfile? _profile;
  ContributionSummary? _summary;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      if (_profile == null) _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        getCurrentUserProfile(),
        getMyContributionSummary(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as CurrentUserProfile;
        _summary = results[1] as ContributionSummary;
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

  String _roleLabel(String role) => switch (role) {
        'admin' => 'Administrator',
        'microfinance' => 'Microfinance Officer',
        'savings' => 'Savings / Cashier Desk',
        'logistics' => 'Logistics Staff',
        'production' => 'Production Staff',
        'marketing' => 'Marketing Staff',
        'member' => 'Cooperative Member',
        _ => role,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          const FinAppBar(
            title: 'Membership',
            subtitle: 'Digital member card & account status',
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
    if (_error != null && _profile == null) {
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

    final p = _profile!;
    final isFullyPledged = p.membershipType == 'FULLY_PLEDGED';
    final statusLabel =
        p.status == 'ACTIVE' ? 'Active' : p.status.toLowerCase();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x16,
        FinSpace.x24,
      ),
      children: [
        _memberCard(p, statusLabel, isFullyPledged),
        const SectionLabel('Account Details'),
        ListGroup(
          children: [
            _detailRow(
              'Membership Class',
              membershipTypeLabel(p.membershipType),
            ),
            _detailRow('Account Status', statusLabel),
            _detailRow('Role', _roleLabel(p.role)),
            _detailRow(
              'Weekly Contributions',
              isFullyPledged ? 'Eligible (₱100 – ₱300/week)' : 'Fully Pledged only',
            ),
          ],
        ),
        const SectionLabel(
          'Benefits & Next Steps',
        ),
        Container(
          padding: const EdgeInsets.all(FinSpace.x16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(FinRadius.group),
            border: Border.all(color: FinColors.border),
          ),
          child: isFullyPledged
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StatusPill(
                      'Fully Pledged Member',
                      tone: StatusTone.success,
                    ),
                    const SizedBox(height: FinSpace.x12),
                    const Text(
                      'Your weekly contribution account is active.',
                      style: FinText.rowTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Choose ₱100.00 to ₱300.00 weekly. Each cashier-audited payment splits into Share Capital (20%), Savings (30%), and United Tulong (50%).',
                      style: FinText.meta,
                    ),
                    if (_summary != null) ...[
                      const SizedBox(height: FinSpace.x12),
                      Text(
                        'Current Share Capital: ₱${formatPeso(_summary!.shareCapitalTotal)}',
                        style: FinText.money,
                      ),
                    ],
                    const SizedBox(height: FinSpace.x16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ShareCapitalScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.pie_chart_outline, size: 18),
                        label: const Text('View Share Capital & Receipts'),
                        style: FilledButton.styleFrom(
                          backgroundColor: FinColors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(FinRadius.row),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StatusPill(
                      'Upgrade Path',
                      tone: StatusTone.info,
                    ),
                    const SizedBox(height: FinSpace.x12),
                    const Text(
                      'Becoming a Fully Pledged Member',
                      style: FinText.rowTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Complete your Pre-Membership Education Seminar (PMES) and coordinate with cooperative administrators for your membership upgrade to unlock weekly Share Capital contributions.',
                      style: FinText.meta,
                    ),
                    const SizedBox(height: FinSpace.x16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PmesInfoScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FinRadius.row),
                              ),
                            ),
                            child: const Text('PMES Guide'),
                          ),
                        ),
                        const SizedBox(width: FinSpace.x12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PmesSeminarsScreen(),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: FinColors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FinRadius.row),
                              ),
                            ),
                            child: const Text('Seminars'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _memberCard(
    CurrentUserProfile p,
    String statusLabel,
    bool isFullyPledged,
  ) {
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
              const Expanded(
                child: Text(
                  'PRIC MULTIPURPOSE COOPERATIVE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Colors.white70,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(FinRadius.pill),
                  border: Border.all(color: Colors.white30),
                ),
                child: Text(
                  statusLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          Text(
            p.fullName,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            p.email,
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: FinSpace.x16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isFullyPledged
                  ? const Color(0x3316A34A)
                  : Colors.white12,
              borderRadius: BorderRadius.circular(FinRadius.row),
              border: Border.all(
                color: isFullyPledged
                    ? const Color(0x804ADE80)
                    : Colors.white24,
              ),
            ),
            child: Text(
              membershipTypeLabel(p.membershipType),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return ListRow(
      child: Row(
        children: [
          Expanded(child: Text(label, style: FinText.meta)),
          Text(
            value,
            style: FinText.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
