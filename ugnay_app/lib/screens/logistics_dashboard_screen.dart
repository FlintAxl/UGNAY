import 'dart:async';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../logistics_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../widgets/app_footer.dart';
import 'create_rental_screen.dart';
import 'home_screen.dart' show logout;
import 'rental_detail_screen.dart';

class LogisticsDashboardScreen extends StatefulWidget {
  final String fullName;

  const LogisticsDashboardScreen({super.key, required this.fullName});

  @override
  State<LogisticsDashboardScreen> createState() =>
      _LogisticsDashboardScreenState();
}

class _LogisticsDashboardScreenState extends State<LogisticsDashboardScreen> {
  late Future<LogisticsSummary> _summaryFuture;
  int _tabIndex = 0;

  final _rentalsKey = GlobalKey<_RentalsTabState>();
  final _inventoryKey = GlobalKey<_InventoryTabState>();

  @override
  void initState() {
    super.initState();
    _reloadSummary();
  }

  void _reloadSummary() {
    setState(() {
      _summaryFuture = getLogisticsSummary();
    });
  }

  void _refreshAll() {
    _reloadSummary();
    if (_tabIndex == 0) {
      _rentalsKey.currentState?.reload();
    } else {
      _inventoryKey.currentState?.reload();
    }
  }

  void _jumpToRentals(String status) {
    setState(() => _tabIndex = 0);
    _rentalsKey.currentState?.selectStatus(status);
  }

  void _jumpToInventory() {
    setState(() => _tabIndex = 1);
    _inventoryKey.currentState?.selectCategory(null);
  }

  Future<void> _openCreateRental() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateRentalScreen()),
    );
    if (!mounted) return;
    _reloadSummary();
    _rentalsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final onRentalsTab = _tabIndex == 0;
    return Scaffold(
      backgroundColor: FinColors.page,
      bottomNavigationBar: const AppFooter(current: AppFooterTab.dashboard),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: FinColors.blue,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: onRentalsTab
            ? _openCreateRental
            : () => _inventoryKey.currentState?.openAddItemDialog(),
        icon: Icon(
          onRentalsTab ? Icons.add : Icons.add_box_outlined,
          size: 18,
        ),
        label: Text(
          onRentalsTab ? 'New rental' : 'New item',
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
                FinSpace.x8,
                FinSpace.x16,
                0,
              ),
              child: FutureBuilder<LogisticsSummary>(
                future: _summaryFuture,
                builder: (context, snapshot) {
                  return _LogisticsHeroCard(
                    fullName: widget.fullName,
                    summary: snapshot.data,
                    loading: snapshot.connectionState != ConnectionState.done,
                    onRefresh: _refreshAll,
                    onLogout: () => logout(context),
                    onTapOut: () => _jumpToRentals('OUT'),
                    onTapOverdue: () => _jumpToRentals('OVERDUE'),
                    onTapUnpaid: () => _jumpToRentals('UNPAID'),
                    onTapDrafts: () => _jumpToRentals('DRAFT'),
                    onTapItems: _jumpToInventory,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                FinSpace.x16,
                FinSpace.x8,
                FinSpace.x16,
                FinSpace.x4,
              ),
              child: FinSegmentedToggle<int>(
                compact: true,
                options: const [
                  (
                    value: 0,
                    label: 'Rentals',
                    icon: Icons.receipt_long_outlined,
                  ),
                  (
                    value: 1,
                    label: 'Inventory',
                    icon: Icons.inventory_2_outlined,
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
                  _RentalsTab(
                    key: _rentalsKey,
                    onRentalUpdated: _reloadSummary,
                    onCreateRental: _openCreateRental,
                  ),
                  _InventoryTab(
                    key: _inventoryKey,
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

class _LogisticsHeroCard extends StatelessWidget {
  final String fullName;
  final LogisticsSummary? summary;
  final bool loading;
  final VoidCallback onRefresh;
  final VoidCallback onLogout;
  final VoidCallback onTapOut;
  final VoidCallback onTapOverdue;
  final VoidCallback onTapUnpaid;
  final VoidCallback onTapDrafts;
  final VoidCallback onTapItems;

  const _LogisticsHeroCard({
    required this.fullName,
    required this.summary,
    required this.loading,
    required this.onRefresh,
    required this.onLogout,
    required this.onTapOut,
    required this.onTapOverdue,
    required this.onTapUnpaid,
    required this.onTapDrafts,
    required this.onTapItems,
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
    final overdueCount = summary?.overdue ?? 0;
    final unpaidCount = summary?.unpaidReturned ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: FinColors.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Logistics',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.3,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_greeting, $_firstName · $date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              _HeroIconButton(
                tooltip: 'Refresh',
                icon: Icons.refresh,
                onTap: onRefresh,
              ),
              const SizedBox(width: 6),
              _HeroIconButton(
                tooltip: 'Log out',
                icon: Icons.logout,
                onTap: onLogout,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.local_shipping_outlined,
                  label: 'Active Out',
                  value: summary?.out,
                  loading: loading,
                  onTap: onTapOut,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.warning_amber_rounded,
                  label: 'Overdue',
                  value: summary?.overdue,
                  loading: loading,
                  attentionDot: overdueCount > 0,
                  onTap: onTapOverdue,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: _HeroKpiTile(
                  icon: Icons.payments_outlined,
                  label: 'Unpaid',
                  value: summary?.unpaidReturned,
                  loading: loading,
                  attentionDot: unpaidCount > 0,
                  onTap: onTapUnpaid,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _HeroSecondaryPill(
                icon: Icons.drafts_outlined,
                label: 'Drafts',
                value: summary?.drafts,
                loading: loading,
                onTap: onTapDrafts,
              ),
              const SizedBox(width: FinSpace.x8),
              _HeroSecondaryPill(
                icon: Icons.inventory_2_outlined,
                label: 'Active Items',
                value: summary?.activeItems,
                loading: loading,
                onTap: onTapItems,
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
            width: 34,
            height: 34,
            child: Center(
              child: Icon(icon, size: 16, color: Colors.white),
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
  final bool attentionDot;
  final VoidCallback onTap;

  const _HeroKpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.loading,
    this.attentionDot = false,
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
                  if (attentionDot)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFCA5A5),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (loading && value == null)
                Container(
                  width: 28,
                  height: 18,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(6),
                  ),
                )
              else
                Text(
                  value == null ? '—' : '$value',
                  style: const TextStyle(
                    fontSize: 18,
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

class _HeroSecondaryPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? value;
  final bool loading;
  final VoidCallback onTap;

  const _HeroSecondaryPill({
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
      shape: StadiumBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: Colors.white70),
              const SizedBox(width: 5),
              Text(
                '$label: ',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Colors.white70,
                ),
              ),
              if (loading && value == null)
                Container(
                  width: 16,
                  height: 11,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(4),
                  ),
                )
              else
                Text(
                  value == null ? '—' : '$value',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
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

// ============================================================ Rentals Tab

class _RentalsTab extends StatefulWidget {
  final VoidCallback onRentalUpdated;
  final VoidCallback onCreateRental;

  const _RentalsTab({
    super.key,
    required this.onRentalUpdated,
    required this.onCreateRental,
  });

  @override
  State<_RentalsTab> createState() => _RentalsTabState();
}

class _RentalsTabState extends State<_RentalsTab> {
  String _selectedStatus = 'OUT';
  final _searchController = TextEditingController();
  Timer? _debounce;
  late Future<List<RentalSummary>> _future;

  static const _statusOptions = [
    (value: 'OUT', label: 'Active Out'),
    (value: 'OVERDUE', label: 'Overdue'),
    (value: 'UNPAID', label: 'Unpaid'),
    (value: 'DRAFT', label: 'Drafts'),
    (value: 'RETURNED', label: 'Returned'),
    (value: 'ALL', label: 'All'),
  ];

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void reload() {
    setState(() {
      _future = listRentals(
        status: _selectedStatus,
        q: _searchController.text,
      );
    });
  }

  void selectStatus(String status) {
    if (_selectedStatus == status) return;
    setState(() => _selectedStatus = status);
    reload();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) reload();
    });
  }

  StatusTone _statusTone(String status) => switch (status) {
        'RELEASED' => StatusTone.info,
        'RETURNED' => StatusTone.success,
        'CANCELLED' => StatusTone.danger,
        _ => StatusTone.neutral,
      };

  String _statusLabel(String status) => switch (status) {
        'RELEASED' => 'Released',
        'RETURNED' => 'Returned',
        'CANCELLED' => 'Cancelled',
        'DRAFT' => 'Draft',
        _ => status,
      };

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
                  for (var i = 0; i < _statusOptions.length; i++) ...[
                    if (i > 0) const SizedBox(width: FinSpace.x8),
                    FinFilterPill(
                      label: _statusOptions[i].label,
                      selected: _selectedStatus == _statusOptions[i].value,
                      onTap: () => selectStatus(_statusOptions[i].value),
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
            controller: _searchController,
            style: FinText.body,
            decoration: finInputDecoration(
              hint: 'Search borrower, member, or rental #',
              icon: Icons.search,
              fillColor: Colors.white,
              isDense: true,
            ).copyWith(
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear,
                        size: 18,
                        color: FinColors.muted,
                      ),
                      onPressed: () {
                        _debounce?.cancel();
                        _searchController.clear();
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
              widget.onRentalUpdated();
            },
            child: FutureBuilder<List<RentalSummary>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SkeletonList(rows: 5);
                }
                if (snapshot.hasError) {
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
                        icon: Icons.cloud_off_outlined,
                        title: 'Could not load rentals',
                        subtitle: snapshot.error.toString(),
                        action: FilledButton.icon(
                          onPressed: reload,
                          style: FilledButton.styleFrom(
                            backgroundColor: FinColors.blue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                FinRadius.row,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                  );
                }

                final rentals = snapshot.data ?? [];
                if (rentals.isEmpty) {
                  final hasQuery = _searchController.text.trim().isNotEmpty;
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
                        icon: Icons.receipt_long_outlined,
                        title: hasQuery
                            ? 'No matching rentals'
                            : 'No rentals under this filter',
                        subtitle: hasQuery
                            ? 'Try a different borrower name, member, or rental number.'
                            : 'Equipment and tela rentals will appear here.',
                        action: !hasQuery
                            ? FilledButton.icon(
                                onPressed: widget.onCreateRental,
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
                                label: const Text('New rental'),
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
                  itemCount: rentals.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: FinSpace.x12),
                  itemBuilder: (context, index) {
                    final r = rentals[index];
                    final hasBalance = (double.tryParse(r.balance) ?? 0) > 0;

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
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RentalDetailScreen(id: r.id),
                            ),
                          );
                          if (mounted) {
                            reload();
                            widget.onRentalUpdated();
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(FinSpace.x16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(r.rentalNo, style: FinText.label),
                                  StatusPill(
                                    _statusLabel(r.status),
                                    tone: _statusTone(r.status),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (r.memberName != null &&
                                        r.memberName!.isNotEmpty)
                                    ? '${r.borrowerName} (${r.memberName})'
                                    : r.borrowerName,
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
                                        'Pickup: ${formatDisplayDate(r.pickupAt)}'
                                        '${r.dueAt != null ? ' · Due: ${formatDisplayDate(r.dueAt!)}' : ''}'
                                        ' · ${r.itemCount} item${r.itemCount == 1 ? '' : 's'}',
                                        style: FinText.meta,
                                      ),
                                    ],
                                  ),
                                  if (r.isOverdue)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: FinColors.dangerSoft,
                                        borderRadius: BorderRadius.circular(
                                          FinRadius.pill,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.error_outline,
                                            size: 12,
                                            color: FinColors.danger,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${r.daysLate} day${r.daysLate == 1 ? '' : 's'} late',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: FinColors.danger,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Hairline(),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('Total: ', style: FinText.meta),
                                      Money(
                                        '₱${r.totalDue}',
                                        style: FinText.money.copyWith(
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (hasBalance)
                                    Money(
                                      'Balance: ₱${r.balance}',
                                      style: FinText.money.copyWith(
                                        fontSize: 13,
                                        color: FinColors.danger,
                                      ),
                                    )
                                  else
                                    const StatusPill(
                                      'Paid in full',
                                      tone: StatusTone.success,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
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

// ============================================================ Inventory Tab

class _InventoryTab extends StatefulWidget {
  final VoidCallback onChanged;

  const _InventoryTab({super.key, required this.onChanged});

  @override
  State<_InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<_InventoryTab> {
  String? _category;
  final _searchController = TextEditingController();
  Timer? _debounce;
  late Future<List<InventoryItem>> _future;

  static const _categories = [
    (value: null, label: 'All'),
    (value: 'EQUIPMENT', label: 'Equipment'),
    (value: 'COVER_AND_TELA', label: 'Cover & Tela'),
  ];

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void reload() {
    setState(() {
      _future = listInventoryItems(
        category: _category,
        q: _searchController.text,
      );
    });
  }

  void selectCategory(String? category) {
    if (_category == category) return;
    setState(() => _category = category);
    reload();
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) reload();
    });
  }

  Future<void> _showErrorDialog(String title, String message) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title, style: FinText.title),
        content: Text(message, style: FinText.body),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _adjustStock(InventoryItem item) async {
    final controller = TextEditingController(text: item.totalQuantity);
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text('Adjust Stock: ${item.name}', style: FinText.title),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Currently Rented Out: ${item.outQuantity} ${item.unit}',
                style: FinText.meta,
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: controller,
                style: FinText.body,
                keyboardType: item.unit == 'pc'
                    ? TextInputType.number
                    : const TextInputType.numberWithOptions(decimal: true),
                decoration: finInputDecoration(
                  label: 'New Total Owned Quantity (${item.unit})',
                  helperText:
                      'Must be at least ${item.outQuantity} (items out).',
                ),
                validator: (val) {
                  final v = double.tryParse(val ?? '');
                  if (v == null || v < 0) return 'Enter a valid quantity';
                  final out = double.tryParse(item.outQuantity) ?? 0;
                  if (v < out) {
                    return 'Cannot be lower than currently rented ($out)';
                  }
                  if (item.unit == 'pc' && v != v.roundToDouble()) {
                    return 'Pieces must be whole numbers';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: FinColors.muted),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Save Stock'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final newQty = double.tryParse(controller.text) ?? 0;
    try {
      await setInventoryStock(item.id, newQty);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Updated total stock of ${item.name} to $newQty'),
        ),
      );
      reload();
      widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) await _showErrorDialog('Stock Update Failed', e.message);
    }
  }

  Future<void> openAddItemDialog() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String category = 'EQUIPMENT';
    String unit = 'pc';
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Add Inventory Item', style: FinText.title),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    style: FinText.body,
                    decoration: finInputDecoration(label: 'Item Name *'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Min 2 characters'
                        : null,
                  ),
                  const SizedBox(height: FinSpace.x12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: Colors.white,
                    style: FinText.body,
                    decoration: finInputDecoration(label: 'Category'),
                    items: const [
                      DropdownMenuItem(
                        value: 'EQUIPMENT',
                        child: Text('Equipment'),
                      ),
                      DropdownMenuItem(
                        value: 'COVER_AND_TELA',
                        child: Text('Cover & Tela'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: FinSpace.x12),
                  DropdownButtonFormField<String>(
                    initialValue: unit,
                    dropdownColor: Colors.white,
                    style: FinText.body,
                    decoration: finInputDecoration(label: 'Unit'),
                    items: const [
                      DropdownMenuItem(value: 'pc', child: Text('Piece (pc)')),
                      DropdownMenuItem(value: 'yard', child: Text('Yard')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => unit = v);
                    },
                  ),
                  const SizedBox(height: FinSpace.x12),
                  TextFormField(
                    controller: priceCtrl,
                    style: FinText.body,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: finInputDecoration(
                      label: 'Rental Price (₱) *',
                      prefixText: '₱ ',
                    ),
                    validator: (v) {
                      final val = double.tryParse(v ?? '');
                      if (val == null || val < 0) return 'Valid price required';
                      return null;
                    },
                  ),
                  const SizedBox(height: FinSpace.x12),
                  TextFormField(
                    controller: qtyCtrl,
                    style: FinText.body,
                    keyboardType: unit == 'pc'
                        ? TextInputType.number
                        : const TextInputType.numberWithOptions(decimal: true),
                    decoration: finInputDecoration(
                      label: 'Initial Total Quantity ($unit) *',
                    ),
                    validator: (v) {
                      final val = double.tryParse(v ?? '');
                      if (val == null || val < 0) {
                        return 'Valid quantity required';
                      }
                      if (unit == 'pc' && val != val.roundToDouble()) {
                        return 'Must be a whole piece';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: FinColors.muted),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FinColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Create Item'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;

    try {
      final price = double.tryParse(priceCtrl.text) ?? 0.0;
      final qty = double.tryParse(qtyCtrl.text) ?? 0.0;
      await createInventoryItem(
        name: nameCtrl.text.trim(),
        category: category,
        unit: unit,
        price: price,
        totalQuantity: qty,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Item ${nameCtrl.text.toUpperCase()} created')),
      );
      reload();
      widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) await _showErrorDialog('Failed to add item', e.message);
    }
  }

  Future<void> _editItem(InventoryItem item) async {
    final nameCtrl = TextEditingController(text: item.name);
    final priceCtrl = TextEditingController(text: item.price);
    bool isActive = item.isActive;
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text('Edit: ${item.name}', style: FinText.title),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  style: FinText.body,
                  decoration: finInputDecoration(label: 'Item Name *'),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Min 2 characters'
                      : null,
                ),
                const SizedBox(height: FinSpace.x12),
                TextFormField(
                  controller: priceCtrl,
                  style: FinText.body,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: finInputDecoration(
                    label: 'Rental Price (₱) *',
                    prefixText: '₱ ',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val < 0) return 'Valid price required';
                    return null;
                  },
                ),
                const SizedBox(height: FinSpace.x12),
                SwitchListTile(
                  title: const Text('Active for Rental', style: FinText.rowTitle),
                  subtitle: Text(
                    isActive
                        ? 'Available to select'
                        : 'Hidden from rental creation',
                    style: FinText.meta,
                  ),
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: FinColors.muted),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: FinColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;

    try {
      final price = double.tryParse(priceCtrl.text) ?? 0.0;
      await updateInventoryItem(
        item.id,
        name: nameCtrl.text.trim(),
        price: price,
        isActive: isActive,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Item ${item.name} updated')),
      );
      reload();
      widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) await _showErrorDialog('Failed to update item', e.message);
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
                  for (var i = 0; i < _categories.length; i++) ...[
                    if (i > 0) const SizedBox(width: FinSpace.x8),
                    FinFilterPill(
                      label: _categories[i].label,
                      selected: _category == _categories[i].value,
                      onTap: () => selectCategory(_categories[i].value),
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
            controller: _searchController,
            style: FinText.body,
            decoration: finInputDecoration(
              hint: 'Search items by name',
              icon: Icons.search,
              fillColor: Colors.white,
              isDense: true,
            ).copyWith(
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.clear,
                        size: 18,
                        color: FinColors.muted,
                      ),
                      onPressed: () {
                        _debounce?.cancel();
                        _searchController.clear();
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
            child: FutureBuilder<List<InventoryItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SkeletonList(rows: 5);
                }
                if (snapshot.hasError) {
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
                        icon: Icons.cloud_off_outlined,
                        title: 'Could not load inventory',
                        subtitle: snapshot.error.toString(),
                        action: FilledButton.icon(
                          onPressed: reload,
                          style: FilledButton.styleFrom(
                            backgroundColor: FinColors.blue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                FinRadius.row,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry'),
                        ),
                      ),
                    ],
                  );
                }

                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  final hasQuery = _searchController.text.trim().isNotEmpty;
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
                        icon: Icons.inventory_2_outlined,
                        title: hasQuery
                            ? 'No matching items'
                            : 'No inventory items found',
                        subtitle: hasQuery
                            ? 'Try a different item name.'
                            : 'Add rental equipment or cover & tela items here.',
                        action: !hasQuery
                            ? FilledButton.icon(
                                onPressed: openAddItemDialog,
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
                                  Icons.add_box_outlined,
                                  size: 18,
                                ),
                                label: const Text('New item'),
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
                      const SizedBox(height: FinSpace.x12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final avail = double.tryParse(item.availableQuantity) ?? 0;
                    final outQty = double.tryParse(item.outQuantity) ?? 0;
                    final categoryLabel = item.category == 'COVER_AND_TELA'
                        ? 'Cover & Tela'
                        : 'Equipment';

                    return Container(
                      padding: const EdgeInsets.all(FinSpace.x16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(FinRadius.group),
                        border: Border.all(color: FinColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: FinText.rowTitle,
                                ),
                              ),
                              const SizedBox(width: FinSpace.x8),
                              Money(
                                '₱${item.price} / ${item.unit}',
                                style: FinText.money.copyWith(
                                  fontSize: 14,
                                  color: FinColors.blue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: FinSpace.x8,
                            runSpacing: FinSpace.x4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: FinColors.neutralSoft,
                                  borderRadius: BorderRadius.circular(
                                    FinRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  categoryLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: FinColors.muted,
                                  ),
                                ),
                              ),
                              if (!item.isActive)
                                const StatusPill(
                                  'Inactive',
                                  tone: StatusTone.neutral,
                                ),
                            ],
                          ),
                          const SizedBox(height: FinSpace.x12),
                          Container(
                            padding: const EdgeInsets.all(FinSpace.x12),
                            decoration: BoxDecoration(
                              color: FinColors.skeleton,
                              borderRadius: BorderRadius.circular(
                                FinRadius.row,
                              ),
                              border: Border.all(color: FinColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _StockStat(
                                    label: 'Total',
                                    value: '${item.totalQuantity} ${item.unit}',
                                    valueColor: FinColors.ink,
                                  ),
                                ),
                                Expanded(
                                  child: _StockStat(
                                    label: 'Out',
                                    value: '${item.outQuantity} ${item.unit}',
                                    valueColor: outQty > 0
                                        ? FinColors.danger
                                        : FinColors.muted,
                                  ),
                                ),
                                Expanded(
                                  child: _StockStat(
                                    label: 'Available',
                                    value:
                                        '${item.availableQuantity} ${item.unit}',
                                    valueColor: avail > 0
                                        ? FinColors.success
                                        : FinColors.danger,
                                    bold: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: FinSpace.x12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: FinColors.ink,
                                    side: const BorderSide(
                                      color: FinColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        FinRadius.row,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: () => _editItem(item),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Edit',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: FinSpace.x8),
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: FinColors.blueSoft,
                                    foregroundColor: FinColors.blue,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        FinRadius.row,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                  ),
                                  onPressed: () => _adjustStock(item),
                                  icon: const Icon(
                                    Icons.inventory_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Adjust stock',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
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

class _StockStat extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool bold;

  const _StockStat({
    required this.label,
    required this.value,
    required this.valueColor,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: FinText.meta.copyWith(fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
