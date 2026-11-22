import 'package:flutter/material.dart';

import '../production_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _dateLabel(String raw) {
  if (raw.isEmpty) return 'Date to be announced';
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

StatusTone _tone(String status) => switch (status) {
      'OPEN' => StatusTone.success,
      'AWARDED' => StatusTone.info,
      'CANCELLED' => StatusTone.danger,
      _ => StatusTone.neutral,
    };

String _statusLabel(String status) => switch (status) {
      'OPEN' => 'Open',
      'AWARDED' => 'Awarded',
      'CANCELLED' => 'Cancelled',
      _ => status,
    };

/// Read-only history of ginger bidding rounds and their status.
class BiddingHistoryScreen extends StatefulWidget {
  const BiddingHistoryScreen({super.key});

  @override
  State<BiddingHistoryScreen> createState() => _BiddingHistoryScreenState();
}

class _BiddingHistoryScreenState extends State<BiddingHistoryScreen> {
  static const _filters = ['All', 'Open', 'Awarded', 'Cancelled'];
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x4,
    FinSpace.x16,
    FinSpace.x24,
  );

  List<BiddingRound>? _rounds;
  Object? _error;
  bool _loading = true;
  String _filter = 'All';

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
      final rounds = await listPublicRounds();
      if (!mounted) return;
      setState(() {
        _rounds = rounds;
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
      final rounds = await listPublicRounds();
      if (!mounted) return;
      setState(() {
        _rounds = rounds;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  List<BiddingRound> get _visible {
    final rounds = _rounds ?? const <BiddingRound>[];
    if (_filter == 'All') return rounds;
    final status = switch (_filter) {
      'Open' => 'OPEN',
      'Awarded' => 'AWARDED',
      'Cancelled' => 'CANCELLED',
      _ => '',
    };
    return rounds.where((r) => r.status == status).toList();
  }

  @override
  Widget build(BuildContext context) {
    final count = _visible.length;
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: Column(
          children: [
            FinAppBar(
              title: 'Bidding History',
              subtitle: _loading
                  ? 'Loading…'
                  : '$count ${count == 1 ? 'round' : 'rounds'}',
              bottom: FinFilterBar(
                options: _filters,
                selected: _filter,
                onSelected: (value) => setState(() => _filter = value),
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
              title: 'Could not load bidding history',
              subtitle: _error.toString(),
              action: TextButton(
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ),
          ],
        ),
      );
    }

    if (_visible.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: _filter == 'All'
                  ? 'No bidding rounds yet'
                  : 'No $_filter rounds',
              subtitle: 'Ginger bidding rounds and their results will appear here.',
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
          ListGroup(children: [for (final round in _visible) _row(round)]),
        ],
      ),
    );
  }

  Widget _row(BiddingRound round) {
    final title = (round.title ?? '').trim();
    return ListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(round.roundNo, style: FinText.label),
                const SizedBox(height: 3),
                Text(
                  title.isEmpty ? 'Bidding Round' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 4),
                Text(_dateLabel(round.biddingDate), style: FinText.meta),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusPill(_statusLabel(round.status), tone: _tone(round.status)),
              const SizedBox(height: 6),
              Text(
                '${round.entryCount} ${round.entryCount == 1 ? 'entry' : 'entries'}',
                style: FinText.meta,
              ),
              if (round.status == 'AWARDED') ...[
                const SizedBox(height: 2),
                Money(
                  '₱${round.acceptedTotalPrice}',
                  style: FinText.meta.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FinColors.ink,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
