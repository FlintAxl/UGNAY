import 'package:flutter/material.dart';

import '../announcement_api.dart';
import '../contributions_api.dart';
import '../notifications_api.dart';
import '../storage.dart';
import '../ui/widgets.dart';
import '../widgets/app_footer.dart';
import 'about_coop_screen.dart';
import 'announcement_detail_screen.dart';
import 'announcements_screen.dart';
import 'bidding_history_screen.dart';
import 'login_screen.dart';
import 'membership_screen.dart';
import 'notifications_screen.dart';
import 'payment_history_screen.dart';
import 'pmes_info_screen.dart';
import 'pmes_seminars_screen.dart';
import 'rental_catalog_screen.dart';
import 'share_capital_screen.dart';

const _ink = Color(0xFF111827);
const _muted = Color(0xFF6B7280);
const _border = Color(0xFFEEF0F3);
const _blue = Color(0xFF1D4ED8);
const _cardGradient = [Color(0xFF0B2A6F), Color(0xFF1D4ED8)];

const _quickActions = <(IconData, String)>[
  (Icons.school_outlined, 'PMES'),
  (Icons.agriculture_outlined, 'Rental Items'),
  (Icons.gavel, 'Bidding'),
  (Icons.event_outlined, 'Seminar'),
];

const _services = <(IconData, String, Color, Color)>[
  (Icons.pie_chart_outline, 'Share Capital', Color(0xFFEEF2FF), Color(0xFF4F46E5)),
  (Icons.receipt_long_outlined, 'Payment History', Color(0xFFFEF6E4), Color(0xFFD97706)),
  (Icons.badge_outlined, 'Membership', Color(0xFFF5F3FF), Color(0xFF8B5CF6)),
  (Icons.info_outline, 'About PRIC', Color(0xFFECFDF3), Color(0xFF16A34A)),
];

/// Public landing page shown on app start, whether logged in or not.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  String? _role;
  String? _fullName;
  String? _membershipType;
  bool _loaded = false;
  ContributionSummary? _contributionSummary;
  bool _contributionLoading = false;
  int _unreadNotifications = 0;
  List<Announcement> _announcements = [];
  bool _announcementsLoading = true;
  String? _announcementsError;

  bool get _loggedIn => _role != null;

  String get _firstName {
    final name = _fullName?.trim() ?? '';
    if (name.isEmpty) return '';
    return name.split(RegExp(r'\s+')).first;
  }

  String get _initials {
    final name = _fullName?.trim() ?? '';
    if (name.isEmpty) return '';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    final first = parts.first.substring(0, 1);
    final last = parts.last.substring(0, 1);
    return (first + last).toUpperCase();
  }

  @override
  void initState() {
    super.initState();
    _loadSession();
    _loadAnnouncements();
  }

  Future<void> _loadSession() async {
    final token = await TokenStorage.accessToken();
    final role = await TokenStorage.role();
    final name = await TokenStorage.fullName();
    final membership = await TokenStorage.membershipType();
    if (!mounted) return;
    final isLoggedIn = token != null && role != null;
    setState(() {
      _role = isLoggedIn ? role : null;
      _fullName = _role != null ? name : null;
      _membershipType = _role != null ? membership : null;
      if (!isLoggedIn) {
        _contributionSummary = null;
        _unreadNotifications = 0;
      }
      _loaded = true;
    });
    if (isLoggedIn) {
      await Future.wait([
        _loadContributionSummary(),
        _loadUnreadNotifications(),
      ]);
    }
  }

  Future<void> _loadUnreadNotifications() async {
    if (!_loggedIn) return;
    try {
      final count = await getUnreadNotificationCount();
      if (!mounted) return;
      setState(() => _unreadNotifications = count);
    } catch (_) {}
  }

  Future<void> _loadContributionSummary() async {
    if (!_loggedIn) return;
    setState(() => _contributionLoading = true);
    try {
      final summary = await getMyContributionSummary();
      if (!mounted) return;
      setState(() {
        _contributionSummary = summary;
        _contributionLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _contributionLoading = false);
    }
  }

  Future<void> _loadAnnouncements() async {
    if (mounted && _announcements.isEmpty) {
      setState(() {
        _announcementsLoading = true;
        _announcementsError = null;
      });
    }
    try {
      final items = await listPublicAnnouncements(limit: 3);
      if (!mounted) return;
      setState(() {
        _announcements = items;
        _announcementsLoading = false;
        _announcementsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _announcementsLoading = false;
        _announcementsError = e.toString();
      });
    }
  }

  Future<void> _refreshAll() =>
      Future.wait([_loadSession(), _loadAnnouncements()]);

  void _goLogin() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    ).then((_) => _loadSession());
  }

  void _openRentalCatalog() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RentalCatalogScreen()),
    );
  }

  void _openBiddingHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BiddingHistoryScreen()),
    );
  }

  void _openPmesGuide() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PmesInfoScreen()),
    );
  }

  void _openPmesSeminars() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PmesSeminarsScreen()),
    );
  }

  void _openAnnouncements() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AnnouncementsScreen()),
    ).then((_) => _loadAnnouncements());
  }

  void _openAnnouncementDetail(Announcement announcement) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnnouncementDetailScreen(announcement: announcement),
      ),
    );
  }

  void _openShareCapital() {
    if (!_loggedIn) return _goLogin();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShareCapitalScreen()),
    ).then((_) => _loadSession());
  }

  void _openPaymentHistory() {
    if (!_loggedIn) return _goLogin();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
    ).then((_) => _loadSession());
  }

  void _openMembership() {
    if (!_loggedIn) return _goLogin();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MembershipScreen()),
    ).then((_) => _loadSession());
  }

  void _openAboutCoop() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AboutCoopScreen()),
    );
  }

  void _openNotifications() {
    if (!_loggedIn) return _goLogin();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    ).then((_) => _loadSession());
  }

  void _comingSoon() {
    if (!_loggedIn) return _goLogin();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Coming soon')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          color: _blue,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _header(),
              const SizedBox(height: 20),
              _balanceCard(),
              const SizedBox(height: 20),
              _announcementsCard(),
              const SizedBox(height: 20),
              _servicesCard(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppFooter(current: AppFooterTab.home),
    );
  }

  Widget _header() {
    final hasName = _loggedIn && _firstName.isNotEmpty;
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: const Color(0xFFE8EEFB),
          child: _initials.isEmpty
              ? const Icon(Icons.person, color: _blue)
              : Text(
                  _initials,
                  style: const TextStyle(color: _blue, fontWeight: FontWeight.bold),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasName ? 'Hello $_firstName!' : 'Hello, Guest!',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
              const SizedBox(height: 2),
              Text(
                _loggedIn ? 'Welcome Back!' : 'Welcome!',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _openNotifications,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Center(
                    child: Icon(Icons.notifications_none, size: 22, color: _ink),
                  ),
                  if (_unreadNotifications > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        constraints: const BoxConstraints(minWidth: 16),
                        child: Text(
                          _unreadNotifications > 9
                              ? '9+'
                              : '$_unreadNotifications',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _balanceCard() {
    final summary = _contributionSummary;
    final isEligible =
        summary?.eligible ?? (_membershipType == 'FULLY_PLEDGED');
    final displayAmount = !_loggedIn
        ? '₱0.00'
        : _contributionLoading && summary == null
            ? '…'
            : (isEligible && summary != null)
                ? '₱${formatPeso(summary.shareCapitalTotal)}'
                : '₱0.00';
    final helperText = !_loggedIn
        ? 'Log in to view your share capital'
        : !isEligible
            ? 'For fully pledged members'
            : (summary?.paidThisWeek ?? false)
                ? 'Paid this week • Tap for receipts'
                : 'Tap to view breakdown & receipts';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: _cardGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _openShareCapital,
            borderRadius: BorderRadius.circular(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.pie_chart_outline, size: 18, color: Colors.white70),
                    SizedBox(width: 8),
                    Text('Your Share Capital', style: TextStyle(fontSize: 13, color: Colors.white70)),
                    Spacer(),
                    Icon(Icons.chevron_right, size: 18, color: Colors.white70),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  displayAmount,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  helperText,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (icon, label) in _quickActions)
                Expanded(
                  child: _quickAction(
                    icon,
                    label,
                    onTap: switch (label) {
                      'PMES' => _openPmesGuide,
                      'Rental Items' => _openRentalCatalog,
                      'Bidding' => _openBiddingHistory,
                      'Seminar' => _openPmesSeminars,
                      _ => _comingSoon,
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickAction(IconData icon, String label, {required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: const Color(0xFF14275C)),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _announcementsCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Announcements',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _ink),
              ),
              const Spacer(),
              InkWell(
                onTap: _openAnnouncements,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    'See all',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _blue),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_announcementsLoading)
            Container(
              height: 64,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _blue),
                  ),
                  SizedBox(width: 12),
                  Text(
                    'Loading announcements\u2026',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            )
          else if (_announcementsError != null && _announcements.isEmpty)
            InkWell(
              onTap: _loadAnnouncements,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.refresh, size: 18, color: _blue),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Could not load announcements. Tap to retry.',
                        style: TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_announcements.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.campaign_outlined, size: 20, color: _muted),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No announcements right now',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Latest updates from PRIC MPC will appear here.',
                          style: TextStyle(fontSize: 11, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < _announcements.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _announcementTile(_announcements[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _announcementTile(Announcement a) {
    return InkWell(
      onTap: () => _openAnnouncementDetail(a),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEEF2FF),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.campaign_outlined, size: 20, color: _blue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    a.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDisplayDate(a.createdAt),
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20, color: _muted),
          ],
        ),
      ),
    );
  }

  Widget _servicesCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Services',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _ink),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14,
            crossAxisSpacing: 8,
            childAspectRatio: 0.68,
            children: [
              for (final (icon, label, bg, fg) in _services)
                _serviceTile(icon, label, bg, fg),
            ],
          ),
        ],
      ),
    );
  }

  Widget _serviceTile(IconData icon, String label, Color bg, Color fg) {
    return InkWell(
      onTap: switch (label) {
        'Share Capital' => _openShareCapital,
        'Payment History' => _openPaymentHistory,
        'Membership' => _openMembership,
        'About PRIC' => _openAboutCoop,
        _ => _comingSoon,
      },
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 24, color: fg),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: _muted),
          ),
        ],
      ),
    );
  }
}
