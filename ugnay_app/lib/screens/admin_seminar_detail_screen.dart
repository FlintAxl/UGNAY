import 'package:flutter/material.dart';

import '../seminar_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

class AdminSeminarDetailScreen extends StatefulWidget {
  final String seminarId;

  const AdminSeminarDetailScreen({super.key, required this.seminarId});

  @override
  State<AdminSeminarDetailScreen> createState() =>
      _AdminSeminarDetailScreenState();
}

class _AdminSeminarDetailScreenState extends State<AdminSeminarDetailScreen> {
  static const _monthsShort = [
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

  late Future<SeminarAttendance> _future;

  @override
  void initState() {
    super.initState();
    _future = getSeminarAttendance(widget.seminarId);
  }

  Future<void> _reload() async {
    final f = getSeminarAttendance(widget.seminarId);
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // The FutureBuilder shows the error.
    }
  }

  String _dateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final value = DateTime.tryParse(iso);
    if (value == null) return iso;
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${_monthsShort[local.month - 1]} ${local.day}, ${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  Widget _blueInitialAvatar(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
            .toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: FinColors.blueSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: FinColors.blue,
        ),
      ),
    );
  }

  Widget _statTile(String label, int value, Color bg, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: FinSpace.x12,
          vertical: FinSpace.x12,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(FinRadius.row),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCard(SeminarAttendance data) {
    final seminar = data.seminar;
    final phaseLabel = switch (seminar.phase) {
      'UPCOMING' => 'Upcoming',
      'PAST' => 'Past',
      _ => 'Cancelled',
    };
    final phaseTone = switch (seminar.phase) {
      'UPCOMING' => StatusTone.info,
      'PAST' => StatusTone.neutral,
      _ => StatusTone.danger,
    };

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      padding: const EdgeInsets.all(FinSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: FinColors.blueSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.event_available,
                  color: FinColors.blue,
                  size: 22,
                ),
              ),
              const SizedBox(width: FinSpace.x12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PMES SEMINAR', style: FinText.label),
                    const SizedBox(height: 2),
                    Text(seminar.label, style: FinText.title),
                  ],
                ),
              ),
              StatusPill(phaseLabel, tone: phaseTone),
            ],
          ),
          const SizedBox(height: FinSpace.x4),
          Padding(
            padding: const EdgeInsets.only(left: 56),
            child: Text(
              '${seminar.venue} \u00b7 ${data.totals.total} invited',
              style: FinText.meta,
            ),
          ),
          const SizedBox(height: FinSpace.x16),
          Row(
            children: [
              _statTile(
                'Attending',
                data.totals.attending,
                FinColors.successSoft,
                FinColors.success,
              ),
              const SizedBox(width: FinSpace.x8),
              _statTile(
                "Can't attend",
                data.totals.notAttending,
                FinColors.dangerSoft,
                FinColors.danger,
              ),
              const SizedBox(width: FinSpace.x8),
              _statTile(
                'No response',
                data.totals.noResponse,
                FinColors.neutralSoft,
                FinColors.neutral,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _participantRow(
    SeminarParticipant member, {
    required String statusLabel,
    required StatusTone statusTone,
  }) {
    return ListRow(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _blueInitialAvatar(member.fullName),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.fullName.isEmpty ? member.email : member.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinText.rowTitle,
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    member.email,
                    if (member.phone.isNotEmpty) member.phone,
                    if (member.respondedAt != null &&
                        member.respondedAt!.isNotEmpty)
                      'Responded ${_dateTime(member.respondedAt)}',
                  ].where((v) => v.isNotEmpty).join(' · '),
                  style: FinText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x8),
          StatusPill(statusLabel, tone: statusTone),
        ],
      ),
    );
  }

  Widget _section({
    required String title,
    required List<SeminarParticipant> members,
    required String emptyTitle,
    required String statusLabel,
    required StatusTone statusTone,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel('$title (${members.length})'),
        if (members.isEmpty)
          EmptyRow(title: emptyTitle)
        else
          ListGroup(
            children: [
              for (final member in members)
                _participantRow(
                  member,
                  statusLabel: statusLabel,
                  statusTone: statusTone,
                ),
            ],
          ),
      ],
    );
  }

  String _subtitle(AsyncSnapshot<SeminarAttendance> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return 'Loading\u2026';
    if (snapshot.hasError) return 'Could not load';
    final total = snapshot.data!.totals.total;
    return '$total invited member${total == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: FutureBuilder<SeminarAttendance>(
          future: _future,
          builder: (context, snapshot) {
            return Column(
              children: [
                FinAppBar(
                  title: 'Seminar attendance',
                  subtitle: _subtitle(snapshot),
                ),
                Expanded(child: _body(snapshot)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(AsyncSnapshot<SeminarAttendance> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const SkeletonList();
    }

    if (snapshot.hasError) {
      return RefreshIndicator(
        onRefresh: _reload,
        color: FinColors.blue,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x4,
            FinSpace.x16,
            FinSpace.x24,
          ),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            EmptyRow(
              title: 'Could not load attendance',
              subtitle: snapshot.error.toString(),
              action: TextButton(
                onPressed: _reload,
                style: TextButton.styleFrom(foregroundColor: FinColors.blue),
                child: const Text('Retry'),
              ),
            ),
          ],
        ),
      );
    }

    final data = snapshot.data!;
    return RefreshIndicator(
      onRefresh: _reload,
      color: FinColors.blue,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x16,
          FinSpace.x12,
          FinSpace.x16,
          FinSpace.x24,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _headerCard(data),
          const SizedBox(height: FinSpace.x4),
          _section(
            title: 'Attending',
            members: data.attending,
            emptyTitle: 'No members attending yet',
            statusLabel: 'Attending',
            statusTone: StatusTone.success,
          ),
          const SizedBox(height: FinSpace.x4),
          _section(
            title: "Can't attend",
            members: data.notAttending,
            emptyTitle: 'No members declined',
            statusLabel: "Can't attend",
            statusTone: StatusTone.danger,
          ),
          const SizedBox(height: FinSpace.x4),
          _section(
            title: 'No response',
            members: data.noResponse,
            emptyTitle: 'No pending responses',
            statusLabel: 'No response',
            statusTone: StatusTone.neutral,
          ),
        ],
      ),
    );
  }
}
