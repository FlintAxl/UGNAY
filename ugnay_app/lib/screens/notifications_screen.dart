import 'package:flutter/material.dart';

import '../contributions_api.dart';
import '../notifications_api.dart';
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

String _fmtDateTime(String iso) {
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final ap = dt.hour < 12 ? 'AM' : 'PM';
  final min = dt.minute.toString().padLeft(2, '0');
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} $h12:$min $ap';
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = true;
  Object? _error;
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      if (_items.isEmpty) _loading = true;
      _error = null;
    });
    try {
      final items = await listNotifications();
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

  int get _unreadCount => _items.where((n) => !n.isRead).length;

  Future<void> _markAllRead() async {
    setState(() => _markingAll = true);
    try {
      await markAllNotificationsRead();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _openNotification(AppNotification item) async {
    if (!item.isRead) {
      try {
        final updated = await markNotificationRead(item.id);
        if (mounted) {
          setState(() {
            _items = [
              for (final n in _items) n.id == item.id ? updated : n,
            ];
          });
        }
      } catch (_) {}
    }

    final cid = item.contributionId;
    if (cid == null || cid.isEmpty) return;

    try {
      final record = await getMyContribution(cid);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ContributionReceiptScreen(record: record),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          FinAppBar(
            title: 'Notifications',
            subtitle: 'Payment updates & receipts',
            actions: [
              if (_unreadCount > 0)
                TextButton(
                  onPressed: _markingAll ? null : _markAllRead,
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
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
    if (_error != null && _items.isEmpty) {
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

    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(FinSpace.x24),
        children: [
          const SizedBox(height: 60),
          Container(
            padding: const EdgeInsets.all(FinSpace.x24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(FinRadius.group),
              border: Border.all(color: FinColors.border),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.notifications_none,
                  size: 40,
                  color: FinColors.faint,
                ),
                SizedBox(height: FinSpace.x12),
                Text('No notifications yet', style: FinText.rowTitle),
                SizedBox(height: 4),
                Text(
                  'You will be notified here whenever a weekly contribution payment is recorded or voided.',
                  textAlign: TextAlign.center,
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
        ListGroup(
          children: [
            for (final n in _items)
              ListRow(
                onTap: () => _openNotification(n),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: n.isVoided
                            ? FinColors.dangerSoft
                            : FinColors.successSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        n.isVoided
                            ? Icons.cancel_outlined
                            : Icons.check_circle_outline,
                        size: 20,
                        color:
                            n.isVoided ? FinColors.danger : FinColors.success,
                      ),
                    ),
                    const SizedBox(width: FinSpace.x12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              if (!n.isRead) ...[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: FinColors.blue,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  n.title,
                                  style: FinText.rowTitle.copyWith(
                                    fontWeight: n.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (n.receiptNo != null &&
                                  n.receiptNo!.isNotEmpty)
                                StatusPill(
                                  n.receiptNo!,
                                  tone: n.isVoided
                                      ? StatusTone.danger
                                      : StatusTone.info,
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            n.body,
                            style: FinText.body.copyWith(
                              color: n.isRead
                                  ? FinColors.muted
                                  : FinColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _fmtDateTime(n.createdAt),
                            style: FinText.meta,
                          ),
                        ],
                      ),
                    ),
                    if (n.contributionId != null &&
                        n.contributionId!.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: FinColors.muted,
                        ),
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
}
