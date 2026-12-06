import 'package:flutter/material.dart';

import '../admin_pmes_api.dart';
import '../announcement_api.dart';
import '../api_client.dart';
import '../seminar_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../widgets/app_footer.dart';
import 'admin_announcements_screen.dart';
import 'admin_pmes_screen.dart';
import 'admin_seminar_screen.dart';
import 'applicant_detail_screen.dart';
import 'finance_contributions_screen.dart';
import 'home_screen.dart' show logout;

class _DashboardCounts {
  final int? pending;
  final int? active;
  final int? rejected;
  final int? pmes;
  final int? seminars;
  final int? announcements;

  const _DashboardCounts({
    this.pending,
    this.active,
    this.rejected,
    this.pmes,
    this.seminars,
    this.announcements,
  });

  int? get needReview {
    final reviews = [pending, pmes].whereType<int>();
    if (reviews.isEmpty) return null;
    return reviews.fold<int>(0, (sum, n) => sum + n);
  }
}

class AdminDashboardScreen extends StatefulWidget {
  final String fullName;

  const AdminDashboardScreen({super.key, required this.fullName});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  _DashboardCounts _counts = const _DashboardCounts();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<int?> _len<T>(Future<List<T>> future) async {
    try {
      return (await future).length;
    } catch (_) {
      return null;
    }
  }

  Future<int?> _upcomingSeminars() async {
    try {
      final seminars = await listSeminars();
      return seminars
          .where((s) => s.status == 'SCHEDULED' && s.phase == 'UPCOMING')
          .length;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadCounts() async {
    final results = await Future.wait<int?>([
      _len(listApplicants('PENDING')),
      _len(listApplicants('ACTIVE')),
      _len(listApplicants('REJECTED')),
      _len(listAdminPmes('SUBMITTED')),
      _upcomingSeminars(),
      _len(listAdminAnnouncements(status: 'ACTIVE')),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _counts = _DashboardCounts(
        pending: results[0],
        active: results[1],
        rejected: results[2],
        pmes: results[3],
        seminars: results[4],
        announcements: results[5],
      );
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) await _loadCounts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      bottomNavigationBar: const AppFooter(current: AppFooterTab.dashboard),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _loadCounts,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              FinSpace.x20,
              FinSpace.x12,
              FinSpace.x20,
              FinSpace.x24,
            ),
            children: [
              _DashboardCard(
                fullName: widget.fullName,
                needReview: _counts.needReview,
                loading: _loading,
                onLogout: () => logout(context),
              ),
              const SectionLabel('Queues'),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 7,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisExtent: 118,
                  crossAxisSpacing: FinSpace.x12,
                  mainAxisSpacing: FinSpace.x12,
                ),
                itemBuilder: (context, index) {
                  switch (index) {
                    case 0:
                      return _SectionTile(
                        icon: Icons.hourglass_empty,
                        label: 'Pending',
                        count: _counts.pending,
                        onTap: () =>
                            _open(const _ApplicantListPage(status: 'PENDING')),
                      );
                    case 1:
                      return _SectionTile(
                        icon: Icons.people_outline,
                        label: 'Active',
                        count: _counts.active,
                        onTap: () =>
                            _open(const _ApplicantListPage(status: 'ACTIVE')),
                      );
                    case 2:
                      return _SectionTile(
                        icon: Icons.block,
                        label: 'Rejected',
                        count: _counts.rejected,
                        onTap: () =>
                            _open(const _ApplicantListPage(status: 'REJECTED')),
                      );
                    case 3:
                      return _SectionTile(
                        icon: Icons.school_outlined,
                        label: 'PMES',
                        count: _counts.pmes,
                        onTap: () => _open(const AdminPmesScreen()),
                      );
                    case 4:
                      return _SectionTile(
                        icon: Icons.event_outlined,
                        label: 'Seminar',
                        count: _counts.seminars,
                        onTap: () => _open(const AdminSeminarScreen()),
                      );
                    case 5:
                      return _SectionTile(
                        icon: Icons.campaign_outlined,
                        label: 'Announcements',
                        count: _counts.announcements,
                        onTap: () => _open(const AdminAnnouncementsScreen()),
                      );
                    default:
                      return _SectionTile(
                        icon: Icons.account_balance_wallet_outlined,
                        label: 'Contributions',
                        count: null,
                        onTap: () => _open(
                          FinanceContributionsScreen(
                            fullName: widget.fullName,
                            role: 'admin',
                            isRootDashboard: false,
                          ),
                        ),
                      );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  final VoidCallback onTap;

  const _LogoutButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white24,
      shape: const CircleBorder(side: BorderSide(color: Colors.white30)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Icon(Icons.logout, size: 18, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final String fullName;
  final int? needReview;
  final bool loading;
  final VoidCallback onLogout;

  const _DashboardCard({
    required this.fullName,
    required this.needReview,
    required this.loading,
    required this.onLogout,
  });

  String get _firstName {
    final name = fullName.trim();
    if (name.isEmpty) return 'Admin';
    return name.split(RegExp(r'\s+')).first;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String get _summary {
    if (loading) return 'Checking review queue\u2026';
    final count = needReview;
    if (count == null) return 'Review queue unavailable';
    if (count == 0) return 'All caught up';
    if (count == 1) return '1 item needs review';
    return '$count items need review';
  }

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(DateTime.now())
        .toUpperCase();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: Colors.white70,
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: Text(
                  date,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              _LogoutButton(onTap: onLogout),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          const Text(
            'Admin Dashboard',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: FinSpace.x4),
          Text(
            '$_greeting, $_firstName',
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: FinSpace.x16),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FinSpace.x12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(FinRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: FinSpace.x8),
                Text(
                  _summary,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? count;
  final VoidCallback onTap;

  const _SectionTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FinRadius.group),
        side: const BorderSide(color: FinColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(FinSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: FinColors.blueSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 18, color: FinColors.blue),
                  ),
                  const Spacer(),
                  Text(count?.toString() ?? '\u2014', style: FinText.numeral),
                ],
              ),
              const Spacer(),
              Text(label, style: FinText.rowTitle),
            ],
          ),
        ),
      ),
    );
  }
}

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

String _roleLabel(String role) {
  if (role.isEmpty) return 'Member';
  final value = role.toLowerCase();
  return value[0].toUpperCase() + value.substring(1);
}

String _membershipLabel(String? value) => switch (value) {
  'FULLY_PLEDGED' => 'Fully pledged',
  'ASSOCIATE' => 'Associate',
  _ => 'Not set',
};

class _ApplicantListPage extends StatefulWidget {
  final String status;

  const _ApplicantListPage({required this.status});

  @override
  State<_ApplicantListPage> createState() => _ApplicantListPageState();
}

class _ApplicantListPageState extends State<_ApplicantListPage> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x4,
    FinSpace.x16,
    FinSpace.x24,
  );

  List<Applicant>? _items;
  Object? _error;
  bool _loading = true;

  String get _title => switch (widget.status) {
    'ACTIVE' => 'Active members',
    'REJECTED' => 'Rejected applications',
    _ => 'Pending applicants',
  };

  String get _noun => widget.status == 'ACTIVE' ? 'member' : 'applicant';

  String get _emptyTitle => switch (widget.status) {
    'ACTIVE' => 'No active members yet',
    'REJECTED' => 'No rejected applications',
    _ => 'No pending applicants',
  };

  String get _emptySubtitle => switch (widget.status) {
    'ACTIVE' => 'Approved member accounts will appear here.',
    'REJECTED' => 'Declined applications will appear here.',
    _ => 'New registrations awaiting review will appear here.',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await listApplicants(widget.status);
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _refresh() async {
    try {
      final items = await listApplicants(widget.status);
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _open(Applicant a) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ApplicantDetailScreen(id: a.id)),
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
        : '$count ${count == 1 ? _noun : '${_noun}s'}';
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: Column(
          children: [
            FinAppBar(title: _title, subtitle: subtitle),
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
              title: 'Could not load applicants',
              subtitle: _error.toString(),
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            ),
          ],
        ),
      );
    }

    final items = _items ?? const <Applicant>[];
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

  Widget _row(Applicant a) {
    final isActive = widget.status == 'ACTIVE';
    final reason = (a.rejectionReason ?? '').trim();
    final subtitle = isActive
        ? '${_roleLabel(a.role)} \u00b7 ${a.email}'
        : a.email;

    return ListRow(
      onTap: () => _open(a),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: FinColors.blueSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              _initials(a.fullName),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: FinColors.blue,
              ),
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.meta,
                ),
                if (widget.status == 'REJECTED' && reason.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Reason: $reason',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FinText.meta,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          if (isActive)
            StatusPill(
              _membershipLabel(a.membershipType),
              tone: a.membershipType == 'FULLY_PLEDGED'
                  ? StatusTone.info
                  : StatusTone.neutral,
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Applied', style: FinText.label),
                const SizedBox(height: 3),
                Text(_dateLabel(a.createdAt), style: FinText.meta),
              ],
            ),
        ],
      ),
    );
  }
}
