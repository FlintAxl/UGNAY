import 'package:flutter/material.dart';

import '../api_client.dart';
import '../seminar_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'admin_seminar_detail_screen.dart';

class AdminSeminarScreen extends StatefulWidget {
  const AdminSeminarScreen({super.key});

  @override
  State<AdminSeminarScreen> createState() => _AdminSeminarScreenState();
}

class _SeminarData {
  final List<PmesPreferenceDate> preferences;
  final List<PmesSeminarSummary> seminars;

  const _SeminarData(this.preferences, this.seminars);
}

class _AdminSeminarScreenState extends State<AdminSeminarScreen> {
  late Future<_SeminarData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SeminarData> _load() async {
    final preferences = await listPmesPreferences();
    final seminars = await listSeminars();
    return _SeminarData(preferences, seminars);
  }

  Future<void> _reload() async {
    final f = _load();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // The FutureBuilder shows the error.
    }
  }

  PmesSeminarSummary? _upcoming(List<PmesSeminarSummary> seminars) {
    for (final s in seminars) {
      if (s.status == 'SCHEDULED' && s.phase == 'UPCOMING') return s;
    }
    return null;
  }

  PmesPreferenceDate? _bestPreference(List<PmesPreferenceDate> prefs) {
    for (final pref in prefs) {
      if (pref.isMostPreferred && !pref.isPast) return pref;
    }
    for (final pref in prefs) {
      if (!pref.isPast) return pref;
    }
    return null;
  }

  // ── Dialogs ──────────────────────────────────────────────────

  Future<void> _message(String title, String text) {
    return showDialog(
      context: context,
      builder: (ctx) => _dialog(
        title: title,
        body: Text(text, style: FinText.body),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _schedule(PmesPreferenceDate pref) =>
      _scheduleDate(pref.date, pref.label, pref.count);

  Future<void> _scheduleDate(String date, String label, int count) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _dialog(
        title: 'Schedule PMES seminar',
        body: Text(
          'Schedule the PMES seminar on $label?\n\n'
          '$count applicant(s) preferred this date.\n\n'
          'All active associate members will be invited.',
          style: FinText.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: FinColors.muted),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Schedule'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await scheduleSeminar(date);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PMES seminar scheduled.')));
      await _reload();
    } on ApiException catch (e) {
      if (mounted) await _message('Could not schedule', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scheduleAnother(
    List<PmesPreferenceDate> prefs,
    PmesSeminarSummary? upcoming,
  ) async {
    if (upcoming != null || _busy) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: 'Choose a Saturday',
      selectableDayPredicate: (day) => day.weekday == DateTime.saturday,
    );
    if (picked == null || !mounted) return;

    final date = _isoDate(picked);
    PmesPreferenceDate? match;
    for (final p in prefs) {
      if (p.date == date) {
        match = p;
        break;
      }
    }
    await _scheduleDate(
      date,
      match?.label ?? _label(picked),
      match?.count ?? 0,
    );
  }

  Future<void> _cancel(PmesSeminarSummary seminar) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelSeminarDialog(dateLabel: seminar.label),
    );
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await cancelSeminar(seminar.id, reason: reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PMES seminar cancelled.')));
      await _reload();
    } on ApiException catch (e) {
      if (mounted) await _message('Could not cancel', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openAttendance(PmesSeminarSummary seminar) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminSeminarDetailScreen(seminarId: seminar.id),
      ),
    );
    if (mounted) _reload();
  }

  // ── Applicants bottom sheet ──────────────────────────────────

  void _showApplicants(PmesPreferenceDate pref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        maxChildSize: 0.85,
        minChildSize: 0.3,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            0,
            FinSpace.x16,
            FinSpace.x24,
          ),
          children: [
            // Header
            Text(pref.label, style: FinText.title),
            const SizedBox(height: FinSpace.x4),
            Row(
              children: [
                Text(
                  '${pref.count} applicant${pref.count == 1 ? '' : 's'}',
                  style: FinText.meta,
                ),
                if (pref.isMostPreferred) ...[
                  const SizedBox(width: FinSpace.x8),
                  const StatusPill('Most preferred', tone: StatusTone.info),
                ],
              ],
            ),
            const SizedBox(height: FinSpace.x16),
            // Applicants
            if (pref.applicants.isEmpty)
              const EmptyRow(title: 'No applicants chose this date')
            else
              ListGroup(
                children: [
                  for (final a in pref.applicants)
                    ListRow(
                      child: Row(
                        children: [
                          _blueInitialAvatar(a.fullName),
                          const SizedBox(width: FinSpace.x12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.fullName.isEmpty ? a.email : a.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FinText.rowTitle,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    a.email,
                                    a.referenceNo ?? '',
                                  ].where((v) => v.isNotEmpty).join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FinText.meta,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  // ── Shared helpers ───────────────────────────────────────────

  Widget _dialog({
    required String title,
    required Widget body,
    required List<Widget> actions,
  }) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Text(title, style: FinText.title),
      content: body,
      actions: actions,
    );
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

  // ── Stat tile ────────────────────────────────────────────────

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

  // ── Upcoming seminar card ────────────────────────────────────

  Widget _upcomingCard(PmesSeminarSummary seminar) {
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
          // Icon + kicker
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
                    Text('UPCOMING SEMINAR', style: FinText.label),
                    const SizedBox(height: 2),
                    Text(seminar.label, style: FinText.title),
                  ],
                ),
              ),
              const StatusPill('Upcoming', tone: StatusTone.info),
            ],
          ),
          const SizedBox(height: FinSpace.x4),
          Padding(
            padding: const EdgeInsets.only(left: 56),
            child: Text(seminar.venue, style: FinText.meta),
          ),
          const SizedBox(height: FinSpace.x16),
          // Stat tiles
          Row(
            children: [
              _statTile(
                'Attending',
                seminar.attending,
                FinColors.successSoft,
                FinColors.success,
              ),
              const SizedBox(width: FinSpace.x8),
              _statTile(
                "Can't attend",
                seminar.notAttending,
                FinColors.dangerSoft,
                FinColors.danger,
              ),
              const SizedBox(width: FinSpace.x8),
              _statTile(
                'No response',
                seminar.noResponse,
                FinColors.neutralSoft,
                FinColors.neutral,
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          // View attendance
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openAttendance(seminar),
              style: FilledButton.styleFrom(
                backgroundColor: FinColors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              icon: const Icon(Icons.people_outline, size: 18),
              label: const Text('View attendance'),
            ),
          ),
          const SizedBox(height: FinSpace.x8),
          // Cancel seminar
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : () => _cancel(seminar),
              style: OutlinedButton.styleFrom(
                foregroundColor: FinColors.danger,
                side: const BorderSide(color: FinColors.danger),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              icon: const Icon(Icons.cancel_outlined, size: 18),
              label: const Text('Cancel seminar'),
            ),
          ),
        ],
      ),
    );
  }

  // ── Preferences section ──────────────────────────────────────

  Widget _preferencesSection(
    List<PmesPreferenceDate> prefs,
    PmesSeminarSummary? upcoming,
    PmesPreferenceDate? best,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Applicant preferences'),
        // CTA: schedule most preferred Saturday
        if (best != null) ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  (upcoming == null && !_busy) ? () => _schedule(best) : null,
              style: FilledButton.styleFrom(
                backgroundColor: FinColors.blue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: FinColors.blueSoft,
                disabledForegroundColor: FinColors.blue.withValues(alpha: 0.5),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              icon: const Icon(Icons.star_outline, size: 18),
              label: const Text('Schedule most preferred Saturday'),
            ),
          ),
          const SizedBox(height: FinSpace.x12),
        ],
        // Preference rows
        if (prefs.isEmpty)
          const EmptyRow(title: 'No applicant preferences yet')
        else
          ListGroup(
            children: [
              for (final pref in prefs) _preferenceRow(pref, upcoming),
            ],
          ),
        const SizedBox(height: FinSpace.x12),
        // Schedule another Saturday
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: (upcoming == null && !_busy)
                ? () => _scheduleAnother(prefs, upcoming)
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: FinColors.blue,
              side: BorderSide(
                color: (upcoming == null && !_busy)
                    ? FinColors.blue
                    : FinColors.border,
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
            ),
            icon: const Icon(Icons.calendar_month, size: 18),
            label: const Text('Schedule another Saturday'),
          ),
        ),
      ],
    );
  }

  Widget _preferenceRow(PmesPreferenceDate pref, PmesSeminarSummary? upcoming) {
    final canSchedule = !pref.isPast && upcoming == null && !_busy;
    return ListRow(
      onTap: () => _showApplicants(pref),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pref.label, style: FinText.rowTitle),
                const SizedBox(height: 3),
                Text(
                  '${pref.count} applicant${pref.count == 1 ? '' : 's'}',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x8),
          if (pref.isMostPreferred && !pref.isPast)
            const StatusPill('Most preferred', tone: StatusTone.info)
          else if (pref.isPast)
            const StatusPill('Past', tone: StatusTone.neutral),
          if (!pref.isPast) ...[
            const SizedBox(width: FinSpace.x8),
            TextButton(
              onPressed: canSchedule ? () => _schedule(pref) : null,
              style: TextButton.styleFrom(
                foregroundColor: FinColors.blue,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('Schedule'),
            ),
          ],
        ],
      ),
    );
  }

  // ── Scheduled seminars section ───────────────────────────────

  Widget _seminarsSection(List<PmesSeminarSummary> seminars) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('Scheduled seminars'),
        if (seminars.isEmpty)
          const EmptyRow(title: 'No seminars scheduled yet')
        else
          ListGroup(
            children: [
              for (final seminar in seminars) _seminarRow(seminar),
            ],
          ),
      ],
    );
  }

  Widget _seminarRow(PmesSeminarSummary seminar) {
    final tone = switch (seminar.phase) {
      'UPCOMING' => StatusTone.info,
      'PAST' => StatusTone.neutral,
      _ => StatusTone.danger,
    };
    final phaseLabel = switch (seminar.phase) {
      'UPCOMING' => 'Upcoming',
      'PAST' => 'Past',
      _ => 'Cancelled',
    };
    return ListRow(
      onTap: () => _openAttendance(seminar),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(seminar.label, style: FinText.rowTitle),
                const SizedBox(height: 3),
                Text(seminar.venue, style: FinText.meta),
                const SizedBox(height: 3),
                Text(
                  'Attending ${seminar.attending} · '
                  "Can't attend ${seminar.notAttending} · "
                  'No response ${seminar.noResponse}',
                  style: FinText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: FinSpace.x8),
          StatusPill(phaseLabel, tone: tone),
        ],
      ),
    );
  }

  // ── Subtitle ─────────────────────────────────────────────────

  String _subtitle(AsyncSnapshot<_SeminarData> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return 'Loading\u2026';
    if (snapshot.hasError) return 'Could not load';
    final count = snapshot.data!.seminars.length;
    return '$count scheduled seminar${count == 1 ? '' : 's'}';
  }

  // ── Build ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FinColors.page,
      body: SafeArea(
        child: FutureBuilder<_SeminarData>(
          future: _future,
          builder: (context, snapshot) {
            return Column(
              children: [
                FinAppBar(
                  title: 'PMES seminars',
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

  Widget _body(AsyncSnapshot<_SeminarData> snapshot) {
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
              title: 'Could not load seminars',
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
    final upcoming = _upcoming(data.seminars);
    final best = _bestPreference(data.preferences);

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
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(bottom: FinSpace.x12),
              child: LinearProgressIndicator(color: FinColors.blue),
            ),
          if (upcoming != null) ...[
            _upcomingCard(upcoming),
            const SizedBox(height: FinSpace.x4),
          ],
          _preferencesSection(data.preferences, upcoming, best),
          const SizedBox(height: FinSpace.x4),
          _seminarsSection(data.seminars),
        ],
      ),
    );
  }
}

// ── Cancel seminar dialog ────────────────────────────────────────

class _CancelSeminarDialog extends StatefulWidget {
  final String dateLabel;

  const _CancelSeminarDialog({required this.dateLabel});

  @override
  State<_CancelSeminarDialog> createState() => _CancelSeminarDialogState();
}

class _CancelSeminarDialogState extends State<_CancelSeminarDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: const Text('Cancel PMES seminar', style: FinText.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cancel the seminar on ${widget.dateLabel}? '
            'Members will no longer see it.',
            style: FinText.body,
          ),
          const SizedBox(height: FinSpace.x16),
          TextField(
            controller: _reason,
            maxLines: 2,
            style: FinText.body,
            decoration: InputDecoration(
              labelText: 'Reason (optional)',
              labelStyle: FinText.meta,
              hintText: 'Enter reason for cancellation',
              hintStyle: FinText.meta,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide:
                    const BorderSide(color: FinColors.blue, width: 1.5),
              ),
              contentPadding: const EdgeInsets.all(FinSpace.x12),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: FinColors.muted),
          child: const Text('Keep seminar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _reason.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.danger,
            foregroundColor: Colors.white,
          ),
          child: const Text('Cancel seminar'),
        ),
      ],
    );
  }
}

// ── Date helpers ─────────────────────────────────────────────────

String _isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _label(DateTime value) {
  const weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final day = value.day.toString().padLeft(2, '0');
  return '${weekdays[value.weekday - 1]}, '
      '${months[value.month - 1]} $day, ${value.year}';
}
