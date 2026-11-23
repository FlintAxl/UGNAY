import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../production_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../widgets/app_footer.dart';
import 'bidding_round_detail_screen.dart';
import 'home_screen.dart' show logout;
import 'production_widgets.dart';

class ProductionDashboardScreen extends StatefulWidget {
  final String fullName;

  const ProductionDashboardScreen({super.key, required this.fullName});

  @override
  State<ProductionDashboardScreen> createState() =>
      _ProductionDashboardScreenState();
}

class _ProductionDashboardScreenState extends State<ProductionDashboardScreen> {
  late Future<ProductionSummary> _summaryFuture;
  int _tabIndex = 0;
  bool _creatingRound = false;

  final _roundsKey = GlobalKey<_RoundsTabState>();
  final _suppliersKey = GlobalKey<_SuppliersTabState>();

  @override
  void initState() {
    super.initState();
    _summaryFuture = getProductionSummary();
  }

  void _reloadSummary() {
    setState(() => _summaryFuture = getProductionSummary());
  }

  void _refreshAll() {
    _reloadSummary();
    if (_tabIndex == 0) {
      _roundsKey.currentState?.reload();
    } else {
      _suppliersKey.currentState?.reload();
    }
  }

  void _jumpToRounds(String status) {
    setState(() => _tabIndex = 0);
    _roundsKey.currentState?.selectStatus(status);
  }

  void _jumpToSuppliers() {
    setState(() => _tabIndex = 1);
    _suppliersKey.currentState?.setActiveOnly(true);
  }

  @override
  Widget build(BuildContext context) {
    final onRoundsTab = _tabIndex == 0;
    return Scaffold(
      backgroundColor: FinColors.page,
      bottomNavigationBar: const AppFooter(current: AppFooterTab.dashboard),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: FinColors.blue,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: onRoundsTab
            ? (_creatingRound
                  ? null
                  : () => _roundsKey.currentState?.openNewRoundSheet())
            : () => _suppliersKey.currentState?.addSupplier(),
        icon: onRoundsTab && _creatingRound
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(onRoundsTab ? Icons.add : Icons.person_add_alt_1, size: 18),
        label: Text(
          onRoundsTab
              ? (_creatingRound ? 'Opening...' : 'New round')
              : 'New supplier',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FinSpace.x16,
                FinSpace.x12,
                FinSpace.x16,
                0,
              ),
              child: FutureBuilder<ProductionSummary>(
                future: _summaryFuture,
                builder: (context, snapshot) {
                  return _ProductionHeroCard(
                    fullName: widget.fullName,
                    summary: snapshot.data,
                    loading: snapshot.connectionState != ConnectionState.done,
                    onRefresh: _refreshAll,
                    onLogout: () => logout(context),
                    onTapOpen: () => _jumpToRounds('OPEN'),
                    onTapAwarded: () => _jumpToRounds('AWARDED'),
                    onTapSuppliers: _jumpToSuppliers,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FinSpace.x16,
                FinSpace.x12,
                FinSpace.x16,
                FinSpace.x4,
              ),
              child: FinSegmentedToggle<int>(
                options: const [
                  (
                    value: 0,
                    label: 'Bidding Rounds',
                    icon: Icons.gavel_outlined,
                  ),
                  (
                    value: 1,
                    label: 'Suppliers',
                    icon: Icons.groups_outlined,
                  ),
                ],
                selected: _tabIndex,
                onSelected: (index) => setState(() => _tabIndex = index),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  _RoundsTab(
                    key: _roundsKey,
                    onChanged: _reloadSummary,
                    onCreatingChanged: (v) {
                      if (mounted) setState(() => _creatingRound = v);
                    },
                  ),
                  _SuppliersTab(
                    key: _suppliersKey,
                    onChanged: _reloadSummary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductionHeroCard extends StatelessWidget {
  final String fullName;
  final ProductionSummary? summary;
  final bool loading;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;
  final VoidCallback onTapOpen;
  final VoidCallback onTapAwarded;
  final VoidCallback onTapSuppliers;

  const _ProductionHeroCard({
    required this.fullName,
    required this.summary,
    required this.loading,
    required this.onRefresh,
    required this.onLogout,
    required this.onTapOpen,
    required this.onTapAwarded,
    required this.onTapSuppliers,
  });

  String get _firstName {
    final name = fullName.trim();
    if (name.isEmpty) return 'Staff';
    return name.split(RegExp(r'\s+')).first;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(DateTime.now())
        .toUpperCase();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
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
              _HeroIconButton(
                tooltip: 'Refresh',
                icon: Icons.refresh,
                onTap: onRefresh,
              ),
              const SizedBox(width: FinSpace.x8),
              _HeroIconButton(
                tooltip: 'Log out',
                icon: Icons.logout,
                onTap: onLogout,
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          const Text(
            'Production',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$_greeting, $_firstName',
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          const SizedBox(height: FinSpace.x16),
          Row(
            children: [
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.gavel_outlined,
                  label: 'Open',
                  value: summary?.openRounds,
                  loading: loading,
                  onTap: onTapOpen,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.verified_outlined,
                  label: 'Awarded',
                  value: summary?.awardedRounds,
                  loading: loading,
                  onTap: onTapAwarded,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.people_outline,
                  label: 'Suppliers',
                  value: summary?.activeSuppliers,
                  loading: loading,
                  onTap: onTapSuppliers,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  const _HeroIconButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white24,
        shape: const CircleBorder(side: BorderSide(color: Colors.white30)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: Icon(icon, size: 18, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroKpiTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? value;
  final bool loading;
  final VoidCallback onTap;

  const _HeroKpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: Colors.white70),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (loading && value == null)
                Container(
                  width: 32,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(6),
                  ),
                )
              else
                Text(
                  value == null ? '—' : '$value',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.0,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================ Rounds tab

class _RoundsTab extends StatefulWidget {
  final VoidCallback onChanged;
  final ValueChanged<bool> onCreatingChanged;

  const _RoundsTab({
    super.key,
    required this.onChanged,
    required this.onCreatingChanged,
  });

  @override
  State<_RoundsTab> createState() => _RoundsTabState();
}

class _RoundsTabState extends State<_RoundsTab> {
  String _status = 'OPEN';
  final _search = TextEditingController();
  Timer? _debounce;
  late Future<List<BiddingRound>> _future;
  bool _creating = false;

  static const _statuses = [
    (value: 'OPEN', label: 'Open'),
    (value: 'AWARDED', label: 'Awarded'),
    (value: 'CANCELLED', label: 'Cancelled'),
    (value: 'ALL', label: 'All'),
  ];

  @override
  void initState() {
    super.initState();
    _future = listRounds(status: _status);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void reload() {
    setState(() => _future = listRounds(status: _status, q: _search.text));
  }

  void selectStatus(String status) {
    if (_status == status) return;
    setState(() => _status = status);
    reload();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) reload();
    });
  }

  Future<void> _open(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BiddingRoundDetailScreen(id: id)),
    );
    if (mounted) {
      reload();
      widget.onChanged();
    }
  }

  Future<void> openNewRoundSheet() async {
    if (_creating) return;
    final data = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _NewRoundSheet(),
    );
    if (data == null || !mounted) return;
    setState(() => _creating = true);
    widget.onCreatingChanged(true);
    try {
      final round = await createRound(
        title: data['title'] as String?,
        notes: data['notes'] as String?,
        image: data['image'] as Uint8List?,
      );
      if (!mounted) return;
      final status = round.facebookPost?.status;
      final message = switch (status) {
        'POSTED' => 'Round opened and posted to Facebook.',
        'FAILED' =>
          'Round opened, but the Facebook post failed. You can retry from the round.',
        'SKIPPED' => 'Round opened. Facebook posting is not configured.',
        _ => 'Round opened.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      await _open(round.id);
    } on ApiException catch (e) {
      if (mounted) {
        await showMessageDialog(context, 'Could not create round', e.message);
      }
    } finally {
      if (mounted) setState(() => _creating = false);
      widget.onCreatingChanged(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x12,
            FinSpace.x16,
            FinSpace.x4,
          ),
          child: SizedBox(
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < _statuses.length; i++) ...[
                    if (i > 0) const SizedBox(width: FinSpace.x8),
                    FinFilterPill(
                      label: _statuses[i].label,
                      selected: _status == _statuses[i].value,
                      onTap: () => selectStatus(_statuses[i].value),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x8,
            FinSpace.x16,
            FinSpace.x4,
          ),
          child: TextField(
            controller: _search,
            style: FinText.body,
            decoration: finInputDecoration(
              hint: 'Search round #, title, or supplier',
              icon: Icons.search,
              fillColor: Colors.white,
              isDense: true,
            ).copyWith(
              suffixIcon: _search.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear,
                        size: 18,
                        color: FinColors.muted,
                      ),
                      onPressed: () {
                        _debounce?.cancel();
                        _search.clear();
                        reload();
                      },
                    )
                  : null,
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (_) {
              _debounce?.cancel();
              reload();
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: FinColors.blue,
            onRefresh: () async {
              reload();
              widget.onChanged();
            },
            child: FutureBuilder<List<BiddingRound>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SkeletonList(rows: 5);
                }
                if (snapshot.hasError) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      ErrorRetry(
                        message: snapshot.error.toString(),
                        onRetry: reload,
                      ),
                    ],
                  );
                }
                final rounds = snapshot.data ?? [];
                if (rounds.isEmpty) {
                  final hasQuery = _search.text.trim().isNotEmpty;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      FinSpace.x16,
                      FinSpace.x12,
                      FinSpace.x16,
                      88,
                    ),
                    children: [
                      EmptyRow(
                        icon: Icons.gavel_outlined,
                        title: hasQuery
                            ? 'No matching rounds'
                            : 'No ${_status == 'ALL' ? '' : '${_status.toLowerCase()} '}rounds yet',
                        subtitle: hasQuery
                            ? 'Try a different round number, title, or supplier.'
                            : 'Bidding rounds and their results will appear here.',
                        action: (_status == 'OPEN' && !hasQuery)
                            ? FilledButton.icon(
                                onPressed: _creating ? null : openNewRoundSheet,
                                style: FilledButton.styleFrom(
                                  backgroundColor: FinColors.blue,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      FinRadius.row,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Open a new round'),
                              )
                            : null,
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    FinSpace.x16,
                    FinSpace.x8,
                    FinSpace.x16,
                    88,
                  ),
                  itemCount: rounds.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: FinSpace.x12),
                  itemBuilder: (context, i) => _RoundCard(
                    round: rounds[i],
                    onTap: () => _open(rounds[i].id),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundCard extends StatelessWidget {
  final BiddingRound round;
  final VoidCallback onTap;

  const _RoundCard({required this.round, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final title = (round.title ?? '').trim();
    final fbStatus = round.facebookPost?.status;

    return Card(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (round.imageUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        round.imageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 60,
                          height: 60,
                          color: FinColors.neutralSoft,
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            size: 20,
                            color: FinColors.faint,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: FinSpace.x12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(round.roundNo, style: FinText.label),
                            StatusChip(round.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title.isNotEmpty ? title : 'Untitled round',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: FinText.rowTitle,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: FinSpace.x8,
                          runSpacing: FinSpace.x4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 13,
                                  color: FinColors.blue,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${formatDisplayDate(round.biddingDate)} · ${round.entryCount} entr${round.entryCount == 1 ? 'y' : 'ies'}',
                                  style: FinText.meta,
                                ),
                              ],
                            ),
                            if (fbStatus == 'FAILED')
                              const _FbBadge(
                                label: 'FB failed',
                                icon: Icons.error_outline,
                                bg: FinColors.dangerSoft,
                                fg: FinColors.danger,
                              )
                            else if (fbStatus == 'POSTED')
                              const _FbBadge(
                                label: 'FB posted',
                                icon: Icons.check_circle_outline,
                                bg: FinColors.blueSoft,
                                fg: FinColors.blue,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (round.status == 'AWARDED') ...[
                const SizedBox(height: 10),
                const Hairline(),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Accepted (${round.acceptedCount})',
                      style: FinText.meta,
                    ),
                    Money(
                      '₱${round.acceptedTotalPrice}',
                      style: FinText.money.copyWith(color: FinColors.navy),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FbBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color bg;
  final Color fg;

  const _FbBadge({
    required this.label,
    required this.icon,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FinRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _NewRoundSheet extends StatefulWidget {
  const _NewRoundSheet();

  @override
  State<_NewRoundSheet> createState() => _NewRoundSheetState();
}

class _NewRoundSheetState extends State<_NewRoundSheet> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  Uint8List? _image;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final picked = await pickPhotos(context, maxCount: 1);
    if (picked.isNotEmpty && mounted) setState(() => _image = picked.first);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          FinSpace.x20,
          FinSpace.x12,
          FinSpace.x20,
          FinSpace.x20 + bottomInset,
        ),
        child: SingleChildScrollView(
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
              const SizedBox(height: FinSpace.x16),
              const Text('New bidding round', style: FinText.title),
              const SizedBox(height: FinSpace.x16),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Title (optional)',
                  hint: 'e.g. October ginger buying',
                  icon: Icons.title_rounded,
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              TextField(
                controller: _notes,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                style: FinText.body,
                decoration: finInputDecoration(
                  label: 'Notes (optional)',
                  icon: Icons.notes_outlined,
                ),
              ),
              const SizedBox(height: FinSpace.x12),
              if (_image == null)
                Material(
                  color: FinColors.blueSoft,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: FinColors.blue.withValues(alpha: 0.35),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _pickCover,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: FinSpace.x16,
                        vertical: 18,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            color: FinColors.blue,
                            size: 20,
                          ),
                          SizedBox(width: FinSpace.x8),
                          Text(
                            'Add cover photo (optional)',
                            style: TextStyle(
                              color: FinColors.blue,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        _image!,
                        width: double.infinity,
                        height: 140,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: IconButton(
                          tooltip: 'Remove photo',
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.white,
                          ),
                          onPressed: () => setState(() => _image = null),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: FinSpace.x8),
              const Text(
                'The photo and round details will be posted to the cooperative Facebook Page.',
                style: FinText.meta,
              ),
              const SizedBox(height: FinSpace.x20),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: FinColors.muted,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: FinSpace.x12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: FinColors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(FinRadius.row),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, {
                        'title': _title.text.trim(),
                        'notes': _notes.text.trim(),
                        'image': _image,
                      }),
                      child: const Text(
                        'Open round',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================ Suppliers tab

class _SuppliersTab extends StatefulWidget {
  final VoidCallback onChanged;

  const _SuppliersTab({super.key, required this.onChanged});

  @override
  State<_SuppliersTab> createState() => _SuppliersTabState();
}

class _SuppliersTabState extends State<_SuppliersTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  bool _activeOnly = true;
  late Future<List<Supplier>> _future;

  @override
  void initState() {
    super.initState();
    _future = listSuppliers(activeOnly: _activeOnly);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void reload() {
    setState(
      () => _future = listSuppliers(activeOnly: _activeOnly, q: _search.text),
    );
  }

  void setActiveOnly(bool value) {
    if (_activeOnly == value) return;
    setState(() => _activeOnly = value);
    reload();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) reload();
    });
  }

  Future<void> addSupplier() async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const SupplierDialog(),
    );
    if (data == null) return;
    try {
      await createSupplier(
        name: data['name'] as String,
        phone: data['phone'] as String,
        address: data['address'] as String,
        notes: data['notes'] as String,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${data['name']} added')),
      );
      reload();
      widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) {
        await showMessageDialog(context, 'Could not add supplier', e.message);
      }
    }
  }

  Future<void> _edit(Supplier s) async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SupplierDialog(supplier: s),
    );
    if (data == null) return;
    try {
      await updateSupplier(
        s.id,
        name: data['name'] as String,
        phone: data['phone'] as String,
        address: data['address'] as String,
        notes: data['notes'] as String,
        isActive: data['is_active'] as bool,
      );
      if (!mounted) return;
      reload();
      widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) {
        await showMessageDialog(
          context,
          'Could not update supplier',
          e.message,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x12,
            FinSpace.x16,
            FinSpace.x4,
          ),
          child: Row(
            children: [
              FinFilterPill(
                label: 'Active only',
                selected: _activeOnly,
                showCheckmark: true,
                onTap: () => setActiveOnly(!_activeOnly),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FinSpace.x16,
            FinSpace.x8,
            FinSpace.x16,
            FinSpace.x4,
          ),
          child: TextField(
            controller: _search,
            style: FinText.body,
            decoration: finInputDecoration(
              hint: 'Search suppliers by name',
              icon: Icons.search,
              fillColor: Colors.white,
              isDense: true,
            ).copyWith(
              suffixIcon: _search.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear,
                        size: 18,
                        color: FinColors.muted,
                      ),
                      onPressed: () {
                        _debounce?.cancel();
                        _search.clear();
                        reload();
                      },
                    )
                  : null,
            ),
            onChanged: _onSearchChanged,
            onSubmitted: (_) {
              _debounce?.cancel();
              reload();
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: FinColors.blue,
            onRefresh: () async {
              reload();
              widget.onChanged();
            },
            child: FutureBuilder<List<Supplier>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SkeletonList(rows: 5);
                }
                if (snapshot.hasError) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      ErrorRetry(
                        message: snapshot.error.toString(),
                        onRetry: reload,
                      ),
                    ],
                  );
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  final hasQuery = _search.text.trim().isNotEmpty;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      FinSpace.x16,
                      FinSpace.x12,
                      FinSpace.x16,
                      88,
                    ),
                    children: [
                      EmptyRow(
                        icon: Icons.groups_outlined,
                        title: hasQuery
                            ? 'No matching suppliers'
                            : 'No suppliers found',
                        subtitle: hasQuery
                            ? 'Try a different supplier name.'
                            : 'Add ginger suppliers here so they can join bidding rounds.',
                        action: !hasQuery
                            ? FilledButton.icon(
                                onPressed: addSupplier,
                                style: FilledButton.styleFrom(
                                  backgroundColor: FinColors.blue,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      FinRadius.row,
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.person_add_alt_1,
                                  size: 18,
                                ),
                                label: const Text('New supplier'),
                              )
                            : null,
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    FinSpace.x16,
                    FinSpace.x8,
                    FinSpace.x16,
                    88,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: FinSpace.x8),
                  itemBuilder: (context, i) {
                    final s = items[i];
                    final details = [
                      if (s.phone != null && s.phone!.isNotEmpty) s.phone!,
                      if (s.address != null && s.address!.isNotEmpty)
                        s.address!,
                    ].join(' · ');
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(FinRadius.group),
                        border: Border.all(color: FinColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: FinSpace.x16,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: FinColors.blueSoft,
                          foregroundColor: FinColors.blue,
                          child: Text(
                            s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        title: Text(s.name, style: FinText.rowTitle),
                        subtitle: details.isEmpty
                            ? null
                            : Text(details, style: FinText.meta),
                        trailing: s.isActive
                            ? const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: FinColors.muted,
                              )
                            : const StatusPill(
                                'Inactive',
                                tone: StatusTone.neutral,
                              ),
                        onTap: () => _edit(s),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
