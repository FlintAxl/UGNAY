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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: FinColors.page,
        bottomNavigationBar: const AppFooter(current: AppFooterTab.dashboard),
        body: Column(
          children: [
            FinAppBar(
              title: 'Logistics',
              subtitle: 'Signed in as ${widget.fullName}',
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh, color: FinColors.ink),
                  onPressed: _reloadSummary,
                ),
                IconButton(
                  tooltip: 'Log out',
                  icon: const Icon(Icons.logout, color: FinColors.ink),
                  onPressed: () => logout(context),
                ),
              ],
              bottom: const TabBar(
                indicatorColor: FinColors.blue,
                labelColor: FinColors.blue,
                unselectedLabelColor: FinColors.muted,
                dividerColor: FinColors.border,
                tabs: [
                  Tab(icon: Icon(Icons.receipt_long), text: 'Rentals'),
                  Tab(
                    icon: Icon(Icons.inventory_2_outlined),
                    text: 'Inventory',
                  ),
                ],
              ),
            ),
            // Top Summary Bar
            FutureBuilder<LogisticsSummary>(
              future: _summaryFuture,
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  final s = snapshot.data!;
                  return Container(
                    margin: const EdgeInsets.fromLTRB(
                      FinSpace.x16,
                      FinSpace.x8,
                      FinSpace.x16,
                      FinSpace.x8,
                    ),
                    padding: const EdgeInsets.all(FinSpace.x8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(FinRadius.group),
                      border: Border.all(color: FinColors.border),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _summaryChip(
                            'Active Out',
                            s.out,
                            bg: FinColors.blueSoft,
                            fg: FinColors.blue,
                          ),
                          const SizedBox(width: 8),
                          _summaryChip(
                            'Overdue',
                            s.overdue,
                            bg: s.overdue > 0
                                ? FinColors.dangerSoft
                                : FinColors.neutralSoft,
                            fg: s.overdue > 0
                                ? FinColors.danger
                                : FinColors.muted,
                          ),
                          const SizedBox(width: 8),
                          _summaryChip(
                            'Unpaid Returned',
                            s.unpaidReturned,
                            bg: s.unpaidReturned > 0
                                ? FinColors.dangerSoft
                                : FinColors.neutralSoft,
                            fg: s.unpaidReturned > 0
                                ? FinColors.danger
                                : FinColors.muted,
                          ),
                          const SizedBox(width: 8),
                          _summaryChip(
                            'Drafts',
                            s.drafts,
                            bg: FinColors.neutralSoft,
                            fg: FinColors.muted,
                          ),
                          const SizedBox(width: 8),
                          _summaryChip(
                            'Active Items',
                            s.activeItems,
                            bg: FinColors.successSoft,
                            fg: FinColors.success,
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            // Tab Contents
            Expanded(
              child: TabBarView(
                children: [
                  _RentalsTab(onRentalUpdated: _reloadSummary),
                  const _InventoryTab(),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: FinColors.blue,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateRentalScreen()),
            );
            _reloadSummary();
          },
          icon: const Icon(Icons.add),
          label: const Text(
            'New Rental',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _summaryChip(
    String label,
    int count, {
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(FinRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ', style: FinText.meta.copyWith(color: fg)),
          Text(
            '$count',
            style: FinText.meta.copyWith(
              fontWeight: FontWeight.bold,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================ Rentals Tab

class _RentalsTab extends StatefulWidget {
  final VoidCallback onRentalUpdated;

  const _RentalsTab({required this.onRentalUpdated});

  @override
  State<_RentalsTab> createState() => _RentalsTabState();
}

class _RentalsTabState extends State<_RentalsTab> {
  String _selectedStatus = 'OUT';
  final _searchController = TextEditingController();
  late Future<List<RentalSummary>> _future;

  static const _statusOptions = [
    {'value': 'OUT', 'label': 'Active Out'},
    {'value': 'OVERDUE', 'label': 'Overdue'},
    {'value': 'UNPAID', 'label': 'Unpaid'},
    {'value': 'DRAFT', 'label': 'Drafts'},
    {'value': 'RETURNED', 'label': 'Returned'},
    {'value': 'ALL', 'label': 'All'},
  ];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = listRentals(status: _selectedStatus, q: _searchController.text);
    });
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso.length >= 10 ? iso.substring(0, 10) : iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Status Filter Chips
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final opt in _statusOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(opt['label']!),
                      selected: _selectedStatus == opt['value'],
                      shape: const StadiumBorder(),
                      side: const BorderSide(color: FinColors.border),
                      backgroundColor: Colors.white,
                      selectedColor: FinColors.blueSoft,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: _selectedStatus == opt['value']
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: _selectedStatus == opt['value']
                            ? FinColors.blue
                            : FinColors.muted,
                      ),
                      onSelected: (selected) {
                        if (selected && _selectedStatus != opt['value']) {
                          setState(() => _selectedStatus = opt['value']!);
                          _reload();
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
        // Search field
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: TextField(
            controller: _searchController,
            style: FinText.body,
            decoration: InputDecoration(
              hintText: 'Search borrower, member, or rental #',
              hintStyle: FinText.meta,
              prefixIcon:
                  const Icon(Icons.search, size: 20, color: FinColors.blue),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          size: 18, color: FinColors.muted),
                      onPressed: () {
                        _searchController.clear();
                        _reload();
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: FinColors.skeleton,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.blue, width: 1.5),
              ),
            ),
            onSubmitted: (_) => _reload(),
          ),
        ),
        // List of Rentals
        Expanded(
          child: RefreshIndicator(
            color: FinColors.blue,
            onRefresh: () async {
              _reload();
              widget.onRentalUpdated();
            },
            child: FutureBuilder<List<RentalSummary>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            snapshot.error.toString(),
                            style: FinText.body,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: FinColors.blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FinRadius.row),
                              ),
                            ),
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final rentals = snapshot.data ?? [];
                if (rentals.isEmpty) {
                  return const Center(
                    child: Text(
                      'No rentals found under this filter.',
                      style: FinText.meta,
                    ),
                  );
                }

                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: rentals.length,
                  separatorBuilder: (ctx, i) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final r = rentals[index];
                    final hasBalance = (double.tryParse(r.balance) ?? 0) > 0;
                    final statusTone = switch (r.status) {
                      'RELEASED' => StatusTone.info,
                      'RETURNED' => StatusTone.success,
                      'CANCELLED' => StatusTone.danger,
                      _ => StatusTone.neutral,
                    };

                    return Card(
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FinRadius.group),
                        side: const BorderSide(color: FinColors.border),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(FinRadius.group),
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RentalDetailScreen(id: r.id),
                            ),
                          );
                          if (mounted) {
                            _reload();
                            widget.onRentalUpdated();
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(FinSpace.x12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    r.rentalNo,
                                    style: FinText.rowTitle,
                                  ),
                                  StatusPill(r.status, tone: statusTone),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (r.memberName != null &&
                                        r.memberName!.isNotEmpty)
                                    ? '${r.borrowerName} (${r.memberName})'
                                    : r.borrowerName,
                                style: FinText.body,
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today,
                                      size: 14, color: FinColors.blue),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Pickup: ${_formatDate(r.pickupAt)}${r.dueAt != null ? ' • Due: ${_formatDate(r.dueAt!)}' : ''}',
                                    style: FinText.meta,
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${r.itemCount} item(s)',
                                    style: FinText.meta,
                                  ),
                                ],
                              ),
                              if (r.isOverdue) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(Icons.error_outline,
                                        size: 14, color: FinColors.danger),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${r.daysLate} day(s) late',
                                      style: FinText.meta.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: FinColors.danger,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Hairline(),
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('Total: ₱${r.totalDue}',
                                      style: FinText.meta),
                                  Text(
                                    hasBalance
                                        ? 'Balance: ₱${r.balance}'
                                        : 'Paid in full',
                                    style: FinText.body.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: hasBalance
                                          ? FinColors.danger
                                          : FinColors.success,
                                    ),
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
  const _InventoryTab();

  @override
  State<_InventoryTab> createState() => _InventoryTabState();
}

class _InventoryTabState extends State<_InventoryTab> {
  String? _category;
  final _searchController = TextEditingController();
  late Future<List<InventoryItem>> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future =
          listInventoryItems(category: _category, q: _searchController.text);
    });
  }

  InputDecoration _dialogInputDecoration({
    required String labelText,
    String? helperText,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: labelText,
      labelStyle: FinText.meta,
      helperText: helperText,
      helperStyle: FinText.meta,
      prefixText: prefixText,
      filled: true,
      fillColor: FinColors.skeleton,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FinRadius.row),
        borderSide: const BorderSide(color: FinColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FinRadius.row),
        borderSide: const BorderSide(color: FinColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FinRadius.row),
        borderSide: const BorderSide(color: FinColors.blue, width: 1.5),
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
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FinRadius.group),
        ),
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
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                keyboardType: item.unit == 'pc'
                    ? TextInputType.number
                    : const TextInputType.numberWithOptions(decimal: true),
                decoration: _dialogInputDecoration(
                  labelText: 'New Total Owned Quantity (${item.unit})',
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
            content: Text('Updated total stock of ${item.name} to $newQty')),
      );
      _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.group),
          ),
          title: const Text('Stock Update Failed', style: FinText.title),
          content: Text(e.message, style: FinText.body),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: FinColors.blue),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _addItem() async {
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
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.group),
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
                    decoration:
                        _dialogInputDecoration(labelText: 'Item Name *'),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Min 2 characters'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: Colors.white,
                    style: FinText.body,
                    decoration: _dialogInputDecoration(labelText: 'Category'),
                    items: const [
                      DropdownMenuItem(
                          value: 'EQUIPMENT', child: Text('Equipment')),
                      DropdownMenuItem(
                          value: 'COVER_AND_TELA', child: Text('Cover & Tela')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: unit,
                    dropdownColor: Colors.white,
                    style: FinText.body,
                    decoration: _dialogInputDecoration(labelText: 'Unit'),
                    items: const [
                      DropdownMenuItem(value: 'pc', child: Text('Piece (pc)')),
                      DropdownMenuItem(value: 'yard', child: Text('Yard')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => unit = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _dialogInputDecoration(
                      labelText: 'Rental Price (₱) *',
                      prefixText: '₱ ',
                    ),
                    validator: (v) {
                      final val = double.tryParse(v ?? '');
                      if (val == null || val < 0) return 'Valid price required';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType: unit == 'pc'
                        ? TextInputType.number
                        : const TextInputType.numberWithOptions(decimal: true),
                    decoration: _dialogInputDecoration(
                      labelText: 'Initial Total Quantity ($unit) *',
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
      _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.group),
          ),
          title: const Text('Failed to add item', style: FinText.title),
          content: Text(e.message, style: FinText.body),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: FinColors.blue),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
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
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.group),
          ),
          title: Text('Edit: ${item.name}', style: FinText.title),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: _dialogInputDecoration(labelText: 'Item Name *'),
                  validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Min 2 characters'
                        : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: priceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _dialogInputDecoration(
                    labelText: 'Rental Price (₱) *',
                    prefixText: '₱ ',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val < 0) return 'Valid price required';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Active for Rental', style: FinText.body),
                  subtitle: Text(
                    isActive
                        ? 'Available to select'
                        : 'Hidden from rental creation',
                    style: FinText.meta,
                  ),
                  value: isActive,
                  activeTrackColor: FinColors.blue,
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
      _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.group),
          ),
          title: const Text('Failed to update item', style: FinText.title),
          content: Text(e.message, style: FinText.body),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: FinColors.blue),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Category Chips
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _category == null,
                shape: const StadiumBorder(),
                side: const BorderSide(color: FinColors.border),
                backgroundColor: Colors.white,
                selectedColor: FinColors.blueSoft,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      _category == null ? FontWeight.w600 : FontWeight.w500,
                  color: _category == null ? FinColors.blue : FinColors.muted,
                ),
                onSelected: (selected) {
                  if (selected && _category != null) {
                    setState(() => _category = null);
                    _reload();
                  }
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Equipment'),
                selected: _category == 'EQUIPMENT',
                shape: const StadiumBorder(),
                side: const BorderSide(color: FinColors.border),
                backgroundColor: Colors.white,
                selectedColor: FinColors.blueSoft,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: _category == 'EQUIPMENT'
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: _category == 'EQUIPMENT'
                      ? FinColors.blue
                      : FinColors.muted,
                ),
                onSelected: (selected) {
                  if (selected && _category != 'EQUIPMENT') {
                    setState(() => _category = 'EQUIPMENT');
                    _reload();
                  }
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Cover & Tela'),
                selected: _category == 'COVER_AND_TELA',
                shape: const StadiumBorder(),
                side: const BorderSide(color: FinColors.border),
                backgroundColor: Colors.white,
                selectedColor: FinColors.blueSoft,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: _category == 'COVER_AND_TELA'
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: _category == 'COVER_AND_TELA'
                      ? FinColors.blue
                      : FinColors.muted,
                ),
                onSelected: (selected) {
                  if (selected && _category != 'COVER_AND_TELA') {
                    setState(() => _category = 'COVER_AND_TELA');
                    _reload();
                  }
                },
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _addItem,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Item',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                ),
              ),
            ],
          ),
        ),
        // Search
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: TextField(
            controller: _searchController,
            style: FinText.body,
            decoration: InputDecoration(
              hintText: 'Search items by name',
              hintStyle: FinText.meta,
              prefixIcon:
                  const Icon(Icons.search, size: 20, color: FinColors.blue),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear,
                          size: 18, color: FinColors.muted),
                      onPressed: () {
                        _searchController.clear();
                        _reload();
                      },
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: FinColors.skeleton,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
                borderSide: const BorderSide(color: FinColors.blue, width: 1.5),
              ),
            ),
            onSubmitted: (_) => _reload(),
          ),
        ),
        // Inventory List
        Expanded(
          child: RefreshIndicator(
            color: FinColors.blue,
            onRefresh: () async => _reload(),
            child: FutureBuilder<List<InventoryItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            snapshot.error.toString(),
                            style: FinText.body,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: FinColors.blue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(FinRadius.row),
                              ),
                            ),
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return const Center(
                    child: Text('No inventory items found.',
                        style: FinText.meta),
                  );
                }

                return ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (ctx, i) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final avail = double.tryParse(item.availableQuantity) ?? 0;
                    final outQty = double.tryParse(item.outQuantity) ?? 0;

                    return Card(
                      elevation: 0,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(FinRadius.group),
                        side: const BorderSide(color: FinColors.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(FinSpace.x12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: FinText.rowTitle,
                                  ),
                                ),
                                Text(
                                  '₱${item.price} / ${item.unit}',
                                  style: FinText.body.copyWith(
                                    color: FinColors.blue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  item.category.replaceAll('_', ' '),
                                  style: FinText.meta,
                                ),
                                const Spacer(),
                                if (!item.isActive)
                                  const StatusPill('Inactive',
                                      tone: StatusTone.neutral),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Hairline(),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        'Total: ${item.totalQuantity} ${item.unit}',
                                        style: FinText.meta),
                                    Text('Out: ${item.outQuantity} ${item.unit}',
                                        style: FinText.meta.copyWith(
                                          color: outQty > 0
                                              ? FinColors.danger
                                              : FinColors.muted,
                                        )),
                                    Text(
                                        'Available: ${item.availableQuantity} ${item.unit}',
                                        style: FinText.meta.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: avail > 0
                                              ? FinColors.success
                                              : FinColors.danger,
                                        )),
                                  ],
                                ),
                                Row(
                                  children: [
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: FinColors.blue,
                                        side: const BorderSide(
                                            color: FinColors.blue),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              FinRadius.row),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                      ),
                                      onPressed: () => _editItem(item),
                                      icon:
                                          const Icon(Icons.edit_note, size: 16),
                                      label: const Text('Edit',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                    const SizedBox(width: 6),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: FinColors.blue,
                                        side: const BorderSide(
                                            color: FinColors.blue),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              FinRadius.row),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                      ),
                                      onPressed: () => _adjustStock(item),
                                      icon: const Icon(Icons.inventory,
                                          size: 16),
                                      label: const Text('Stock',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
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
