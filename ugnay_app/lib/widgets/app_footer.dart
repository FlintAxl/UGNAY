import 'package:flutter/material.dart';

import '../storage.dart';
import '../screens/home_screen.dart'
    show logout, membershipTypeLabel, roleHasDashboard, screenForRole;
import '../screens/landing_screen.dart';
import '../screens/login_screen.dart';
import '../screens/pmes_login_screen.dart';
import '../screens/register_screen.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

enum AppFooterTab { home, dashboard, account, login, register, pmes }

/// Reusable bottom navigation shown on top-level screens.
/// Guests see Home | Log in | Register | PMES; logged-in users see
/// Home | Dashboard | Account. Session is loaded from secure storage.
class AppFooter extends StatefulWidget {
  final AppFooterTab current;

  const AppFooter({super.key, required this.current});

  @override
  State<AppFooter> createState() => _AppFooterState();
}

class _AppFooterState extends State<AppFooter> {
  String? _role;
  String? _fullName;
  String? _membershipType;
  bool _loaded = false;

  bool get _loggedIn => _role != null;
  bool get _hasDashboard => _loggedIn && roleHasDashboard(_role);

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final token = await TokenStorage.accessToken();
    final role = await TokenStorage.role();
    final name = await TokenStorage.fullName();
    final membership = await TokenStorage.membershipType();
    if (!mounted) return;
    setState(() {
      _role = (token != null && role != null) ? role : null;
      _fullName = _role != null ? name : null;
      _membershipType = _role != null ? membership : null;
      _loaded = true;
    });
  }

  void _goHome() {
    if (widget.current == AppFooterTab.home) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LandingScreen()),
      (route) => false,
    );
  }

  void _goDashboard() {
    if (!_loggedIn) return _goLogin();
    if (!_hasDashboard) return _goHome();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => screenForRole(
          _role!,
          _fullName ?? '',
          membershipType: _membershipType,
        ),
      ),
      (route) => false,
    );
  }

  void _go(Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    ).then((_) => _loadSession());
  }

  void _goLogin() => _go(const LoginScreen());
  void _goRegister() => _go(const RegisterScreen());
  void _goPmes() => _go(const PmesLoginScreen());

  void _showAccount() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          FinSpace.x20,
          FinSpace.x12,
          FinSpace.x20,
          FinSpace.x20,
        ),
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
            Text(_fullName ?? '', style: FinText.title),
            const SizedBox(height: FinSpace.x8),
            Wrap(
              spacing: FinSpace.x8,
              runSpacing: FinSpace.x8,
              children: [
                StatusPill('Role: ${_role ?? ''}', tone: StatusTone.info),
                if (_role == 'member')
                  StatusPill(membershipTypeLabel(_membershipType)),
              ],
            ),
            const SizedBox(height: FinSpace.x20),
            const Hairline(),
            InkWell(
              onTap: () => logout(context),
              borderRadius: BorderRadius.circular(FinRadius.row),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: FinSpace.x16),
                child: Row(
                  children: [
                    const Icon(Icons.logout, size: 18, color: FinColors.danger),
                    const SizedBox(width: FinSpace.x12),
                    Text(
                      'Log out',
                      style: FinText.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: FinColors.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _select(AppFooterTab tab) {
    switch (tab) {
      case AppFooterTab.home:
        _goHome();
      case AppFooterTab.dashboard:
        _goDashboard();
      case AppFooterTab.account:
        _showAccount();
      case AppFooterTab.login:
        _goLogin();
      case AppFooterTab.register:
        _goRegister();
      case AppFooterTab.pmes:
        _goPmes();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final tabs = _loggedIn
        ? [
            const (AppFooterTab.home, Icons.home_outlined, 'Home'),
            if (_hasDashboard)
              const (
                AppFooterTab.dashboard,
                Icons.dashboard_outlined,
                'Dashboard',
              ),
            const (AppFooterTab.account, Icons.person_outline, 'Account'),
          ]
        : const [
            (AppFooterTab.home, Icons.home_outlined, 'Home'),
            (AppFooterTab.login, Icons.login, 'Log in'),
            (AppFooterTab.register, Icons.app_registration, 'Register'),
            (AppFooterTab.pmes, Icons.assignment_outlined, 'PMES'),
          ];
    var selected = tabs.indexWhere((t) => t.$1 == widget.current);
    if (selected < 0) selected = 0;
    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: FinColors.border)),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: FinSpace.x8,
            vertical: 6,
          ),
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: _FooterTabItem(
                    icon: tabs[i].$2,
                    label: tabs[i].$3,
                    selected: i == selected,
                    onTap: () => _select(tabs[i].$1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FooterTabItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? FinColors.blue : FinColors.muted;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: FinSpace.x4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 40,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? FinColors.blueSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(height: FinSpace.x4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
