import 'package:flutter/material.dart';

import '../announcement_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'announcement_detail_screen.dart';

class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x12,
    FinSpace.x16,
    FinSpace.x24,
  );

  List<Announcement>? _items;
  Object? _error;
  bool _loading = true;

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
      final items = await listPublicAnnouncements();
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
      final items = await listPublicAnnouncements();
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

  void _openDetail(Announcement a) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnnouncementDetailScreen(announcement: a),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = _items?.length ?? 0;
    final subtitle = _loading
        ? 'Loading\u2026'
        : _error != null
            ? 'Could not load'
            : '$count ${count == 1 ? 'announcement' : 'announcements'}';

    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            FinAppBar(title: 'Announcements', subtitle: subtitle),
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
              icon: Icons.error_outline,
              title: 'Could not load announcements',
              subtitle: _error.toString(),
              action: TextButton(onPressed: _load, child: const Text('Retry')),
            ),
          ],
        ),
      );
    }

    final items = _items ?? const <Announcement>[];
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            EmptyRow(
              icon: Icons.campaign_outlined,
              title: 'No announcements right now',
              subtitle: 'Latest updates from PRIC MPC will appear here.',
            ),
          ],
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

  Widget _row(Announcement a) {
    final expiresAt = a.expiresAt;
    final hasExpiry = expiresAt != null && expiresAt.isNotEmpty;
    final meta = hasExpiry
        ? 'Posted ${formatDisplayDate(a.createdAt)} \u00b7 Until ${formatDisplayDate(expiresAt)}'
        : 'Posted ${formatDisplayDate(a.createdAt)}';

    return ListRow(
      onTap: () => _openDetail(a),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: FinColors.blueSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              size: 20,
              color: FinColors.blue,
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 4),
                Text(
                  a.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.meta,
                ),
                const SizedBox(height: 6),
                Text(meta, style: FinText.meta),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x8),
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Icon(Icons.chevron_right, size: 20, color: FinColors.muted),
          ),
        ],
      ),
    );
  }
}
