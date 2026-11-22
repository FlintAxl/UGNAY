import 'package:flutter/material.dart';

import '../pmes_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'pmes_info_screen.dart';

const _description =
    "A one-day orientation on the cooperative's history, vision, mission, "
    'and member benefits. Required for aspiring members before membership '
    'approval.';

const _months = [
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
];
const _weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

/// Read-only view of the currently scheduled PMES seminar.
class PmesSeminarsScreen extends StatefulWidget {
  const PmesSeminarsScreen({super.key});

  @override
  State<PmesSeminarsScreen> createState() => _PmesSeminarsScreenState();
}

class _PmesSeminarsScreenState extends State<PmesSeminarsScreen> {
  static const _pad = EdgeInsets.fromLTRB(
    FinSpace.x16,
    FinSpace.x8,
    FinSpace.x16,
    FinSpace.x24,
  );

  PmesScheduledSeminar? _seminar;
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
      final seminar = await getPublicPmesSeminar();
      if (!mounted) return;
      setState(() {
        _seminar = seminar;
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
      final seminar = await getPublicPmesSeminar();
      if (!mounted) return;
      setState(() {
        _seminar = seminar;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  void _openInfo() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PmesInfoScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: Column(
          children: [
            const FinAppBar(
              title: 'PMES Seminar',
              subtitle: 'Upcoming schedule',
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const SkeletonList(rows: 2);

    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: 'Could not load the seminar',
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

    final seminar = _seminar;
    if (seminar == null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: FinColors.blue,
        child: ListView(
          padding: _pad,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: 'No PMES seminar scheduled',
              subtitle: 'New schedules will appear here once announced.',
              action: TextButton(
                onPressed: _openInfo,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  foregroundColor: FinColors.blue,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('How to apply for PMES'),
              ),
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
          _seminarCard(seminar),
          const SectionLabel('About PMES'),
          Text(
            _description,
            style: FinText.body.copyWith(color: FinColors.muted, height: 1.5),
          ),
          const SizedBox(height: FinSpace.x16),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _openInfo,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: FinColors.blue,
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('How to apply for PMES'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _seminarCard(PmesScheduledSeminar seminar) {
    final day = DateTime.tryParse(seminar.date);
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (day != null) ...[
            _dateBlock(day),
            const SizedBox(width: FinSpace.x12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('SCHEDULED PMES', style: FinText.label),
                const SizedBox(height: 4),
                Text(seminar.label, style: FinText.rowTitle),
                const SizedBox(height: 6),
                Text(seminar.venue, style: FinText.meta),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x8),
          const StatusPill('Scheduled', tone: StatusTone.success),
        ],
      ),
    );
  }

  Widget _dateBlock(DateTime day) {
    return Container(
      width: 64,
      height: 74,
      decoration: BoxDecoration(
        color: FinColors.blueSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _weekdays[day.weekday - 1],
            style: FinText.label.copyWith(color: FinColors.blue),
          ),
          Text(
            '${day.day}',
            style: FinText.numeral.copyWith(color: FinColors.blue),
          ),
          Text(
            _months[day.month - 1],
            style: FinText.label.copyWith(color: FinColors.blue),
          ),
        ],
      ),
    );
  }
}
