import 'package:flutter/material.dart';

import '../api_client.dart';
import '../logistics_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'rental_detail_screen.dart';

class CreateRentalScreen extends StatefulWidget {
  const CreateRentalScreen({super.key});

  @override
  State<CreateRentalScreen> createState() => _CreateRentalScreenState();
}

String _formatQtyValue(double v, bool isPc) {
  if (isPc) return v.round().toString();
  final s = v.toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  if (s.endsWith('0')) return s.substring(0, s.length - 1);
  return s;
}

class _SelectedRentalLine {
  final InventoryItem item;
  final TextEditingController qtyCtrl;
  double quantity;

  _SelectedRentalLine({required this.item, required this.quantity})
      : qtyCtrl = TextEditingController(
          text: _formatQtyValue(quantity, item.unit == 'pc'),
        );

  double get unitPrice => double.tryParse(item.price) ?? 0.0;
  double get lineTotal => quantity * unitPrice;

  void setQuantity(double next) {
    quantity = next;
    final text = _formatQtyValue(next, item.unit == 'pc');
    qtyCtrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void dispose() => qtyCtrl.dispose();
}

class _CreateRentalScreenState extends State<CreateRentalScreen> {
  final _formKey = GlobalKey<FormState>();

  final _borrowerNameCtrl = TextEditingController();
  final _borrowerPhoneCtrl = TextEditingController();
  final _memberNameCtrl = TextEditingController();
  final _referredByCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();

  DateTime _pickupAt = DateTime.now();
  final List<_SelectedRentalLine> _selectedLines = [];
  bool _busy = false;

  List<InventoryItem>? _availableItems;
  bool _loadingItems = false;

  @override
  void initState() {
    super.initState();
    _fetchInventory();
  }

  @override
  void dispose() {
    _borrowerNameCtrl.dispose();
    _borrowerPhoneCtrl.dispose();
    _memberNameCtrl.dispose();
    _referredByCtrl.dispose();
    _venueCtrl.dispose();
    for (final line in _selectedLines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _fetchInventory() async {
    setState(() => _loadingItems = true);
    try {
      final items = await listInventoryItems(activeOnly: true);
      if (mounted) setState(() => _availableItems = items);
    } catch (_) {
      // Handled in UI
    } finally {
      if (mounted) setState(() => _loadingItems = false);
    }
  }

  double get _totalCost =>
      _selectedLines.fold(0.0, (acc, line) => acc + line.lineTotal);

  double get _minDownPayment => _totalCost * 0.5;

  Future<void> _selectPickupDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _pickupAt,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_pickupAt),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _pickupAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  void _openAddItemModal() {
    final available = (_availableItems ?? []).where((item) {
      final isAlreadySelected =
          _selectedLines.any((l) => l.item.id == item.id);
      final hasStock = (double.tryParse(item.availableQuantity) ?? 0) > 0;
      return !isAlreadySelected && hasStock;
    }).toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ItemPickerSheet(
        loading: _loadingItems,
        items: available,
        onSelect: (item) {
          Navigator.pop(ctx);
          final maxAvail = double.tryParse(item.availableQuantity) ?? 1.0;
          final initialQty = maxAvail >= 1.0 ? 1.0 : maxAvail;
          setState(() {
            _selectedLines.add(
              _SelectedRentalLine(item: item, quantity: initialQty),
            );
          });
        },
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedLines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one item to the rental.'),
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final itemsPayload = _selectedLines.map((l) {
        return {
          'item_id': l.item.id,
          'quantity': l.quantity,
        };
      }).toList();

      final created = await createRental(
        borrowerName: _borrowerNameCtrl.text.trim(),
        borrowerPhone: _borrowerPhoneCtrl.text.trim().isEmpty
            ? null
            : _borrowerPhoneCtrl.text.trim(),
        memberName: _memberNameCtrl.text.trim().isEmpty
            ? null
            : _memberNameCtrl.text.trim(),
        referredBy: _referredByCtrl.text.trim().isEmpty
            ? null
            : _referredByCtrl.text.trim(),
        venue: _venueCtrl.text.trim(),
        pickupAt: _pickupAt,
        items: itemsPayload,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Draft rental ${created.rentalNo} created!')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RentalDetailScreen(id: created.id)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Could not create rental', style: FinText.title),
          content: Text(e.message, style: FinText.body),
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _formCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: FinColors.page,
        body: Column(
          children: [
            FinAppBar(
              title: 'New Rental',
              subtitle: 'Create draft rental',
              onBack: _busy ? () {} : null,
            ),
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 2,
                color: FinColors.blue,
                backgroundColor: FinColors.blueSoft,
              ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      FinSpace.x16,
                      FinSpace.x12,
                      FinSpace.x16,
                      FinSpace.x24,
                    ),
                    children: [
                      // Borrower & Event Card
                      _formCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Borrower & Event',
                              style: FinText.rowTitle,
                            ),
                            const SizedBox(height: FinSpace.x16),
                            TextFormField(
                              controller: _borrowerNameCtrl,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.words,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Borrower Name *',
                                icon: Icons.person_outline,
                              ),
                              validator: (v) => (v == null || v.trim().length < 2)
                                  ? 'Enter at least 2 characters'
                                  : null,
                            ),
                            const SizedBox(height: FinSpace.x12),
                            TextFormField(
                              controller: _borrowerPhoneCtrl,
                              enabled: !_busy,
                              keyboardType: TextInputType.phone,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Phone Number (optional)',
                                icon: Icons.phone_outlined,
                              ),
                            ),
                            const SizedBox(height: FinSpace.x12),
                            TextFormField(
                              controller: _memberNameCtrl,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.words,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Member Name (optional)',
                                helperText:
                                    'Leave empty if borrower is not a cooperative member.',
                                icon: Icons.badge_outlined,
                              ),
                            ),
                            const SizedBox(height: FinSpace.x12),
                            TextFormField(
                              controller: _referredByCtrl,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.words,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Referred By (optional)',
                                icon: Icons.handshake_outlined,
                              ),
                            ),
                            const SizedBox(height: FinSpace.x12),
                            TextFormField(
                              controller: _venueCtrl,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.sentences,
                              style: FinText.body,
                              decoration: finInputDecoration(
                                label: 'Event Venue / Location *',
                                icon: Icons.location_on_outlined,
                              ),
                              validator: (v) => (v == null || v.trim().length < 2)
                                  ? 'Enter a valid venue'
                                  : null,
                            ),
                            const SizedBox(height: FinSpace.x12),
                            Material(
                              color: FinColors.skeleton,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  FinRadius.row,
                                ),
                                side: const BorderSide(color: FinColors.border),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _busy ? null : _selectPickupDateTime,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 20,
                                        color: FinColors.blue,
                                      ),
                                      const SizedBox(width: FinSpace.x12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Pick-up Date & Time *',
                                              style: FinText.meta.copyWith(
                                                fontSize: 11,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              formatDisplayDateTime(
                                                _pickupAt.toIso8601String(),
                                              ),
                                              style: FinText.body.copyWith(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right,
                                        color: FinColors.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // Rented Items Card
                      _formCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Rented Items (${_selectedLines.length})',
                                  style: FinText.rowTitle,
                                ),
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: FinColors.blueSoft,
                                    foregroundColor: FinColors.blue,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        FinRadius.row,
                                      ),
                                    ),
                                  ),
                                  onPressed: _busy ? null : _openAddItemModal,
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text(
                                    'Add Item',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: FinSpace.x12),
                            const Hairline(),
                            if (_selectedLines.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(
                                  child: Text(
                                    'No items added yet. Tap "Add Item" to select inventory.',
                                    style: FinText.meta,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              )
                            else
                              for (int i = 0;
                                  i < _selectedLines.length;
                                  i++) ...[
                                if (i > 0) const Hairline(),
                                _buildLineItemRow(i),
                              ],
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),

                      // Financial Summary Card
                      Container(
                        padding: const EdgeInsets.all(FinSpace.x16),
                        decoration: BoxDecoration(
                          color: FinColors.blueSoft,
                          borderRadius: BorderRadius.circular(FinRadius.group),
                          border: Border.all(
                            color: FinColors.blue.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Estimated Total Cost',
                                  style: FinText.rowTitle.copyWith(
                                    color: FinColors.navy,
                                  ),
                                ),
                                Money(
                                  '₱${_totalCost.toStringAsFixed(2)}',
                                  style: FinText.moneyBig.copyWith(
                                    color: FinColors.blue,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Required 50% Down Payment',
                                  style: FinText.body.copyWith(
                                    fontSize: 13,
                                    color: FinColors.navy,
                                  ),
                                ),
                                Money(
                                  '₱${_minDownPayment.toStringAsFixed(2)}',
                                  style: FinText.money.copyWith(
                                    fontSize: 14,
                                    color: FinColors.navy,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Cooperative rule: 50% deposit required at pickup. All equipment may be kept for up to 3 days.',
                              style: FinText.meta.copyWith(
                                color: FinColors.navy.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(
                            _busy ? 'Creating...' : 'Create Draft Rental',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: FinColors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(FinRadius.row),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLineItemRow(int index) {
    final line = _selectedLines[index];
    final maxAvail = double.tryParse(line.item.availableQuantity) ?? 0.0;
    final isPc = line.item.unit == 'pc';
    final minVal = isPc ? 1.0 : 0.5;

    void stepQty(double delta) {
      if (_busy) return;
      final clamped = (line.quantity + delta).clamp(
        minVal <= maxAvail ? minVal : maxAvail,
        maxAvail,
      );
      final rounded = isPc
          ? clamped.roundToDouble()
          : double.parse(clamped.toStringAsFixed(2));
      setState(() => line.setQuantity(rounded));
    }

    return Padding(
      key: ValueKey(line.item.id),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(line.item.name, style: FinText.rowTitle),
                    const SizedBox(height: 2),
                    Text(
                      '₱${line.item.price} / ${line.item.unit} · Avail: ${line.item.availableQuantity} ${line.item.unit}',
                      style: FinText.meta,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Money(
                '₱${line.lineTotal.toStringAsFixed(2)}',
                style: FinText.money.copyWith(color: FinColors.navy),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  color: FinColors.danger,
                  size: 20,
                ),
                tooltip: 'Remove',
                visualDensity: VisualDensity.compact,
                onPressed: _busy
                    ? null
                    : () {
                        setState(() {
                          final removed = _selectedLines.removeAt(index);
                          removed.dispose();
                        });
                      },
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x8),
          Row(
            children: [
              _StepperButton(
                icon: Icons.remove,
                bg: FinColors.skeleton,
                fg: FinColors.ink,
                borderColor: FinColors.border,
                onTap: _busy || line.quantity <= minVal
                    ? null
                    : () => stepQty(-1.0),
              ),
              const SizedBox(width: FinSpace.x8),
              SizedBox(
                width: 112,
                child: TextFormField(
                  controller: line.qtyCtrl,
                  enabled: !_busy,
                  style: FinText.body,
                  keyboardType: isPc
                      ? TextInputType.number
                      : const TextInputType.numberWithOptions(decimal: true),
                  decoration: finInputDecoration(
                    label: 'Qty (${line.item.unit})',
                    isDense: true,
                  ),
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val <= 0) return 'Invalid';
                    if (val > maxAvail) return 'Max $maxAvail';
                    if (isPc && val != val.roundToDouble()) return 'Whole #';
                    return null;
                  },
                  onChanged: (v) {
                    final val = double.tryParse(v);
                    if (val != null && val > 0 && val <= maxAvail) {
                      setState(() => line.quantity = val);
                    }
                  },
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              _StepperButton(
                icon: Icons.add,
                bg: FinColors.blueSoft,
                fg: FinColors.blue,
                borderColor: FinColors.blue.withValues(alpha: 0.3),
                onTap: _busy || line.quantity >= maxAvail
                    ? null
                    : () => stepQty(1.0),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final Color bg;
  final Color fg;
  final Color borderColor;
  final VoidCallback? onTap;

  const _StepperButton({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? bg : FinColors.neutralSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: enabled ? borderColor : FinColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(
            icon,
            size: 18,
            color: enabled ? fg : FinColors.faint,
          ),
        ),
      ),
    );
  }
}

class _ItemPickerSheet extends StatefulWidget {
  final bool loading;
  final List<InventoryItem> items;
  final ValueChanged<InventoryItem> onSelect;

  const _ItemPickerSheet({
    required this.loading,
    required this.items,
    required this.onSelect,
  });

  @override
  State<_ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends State<_ItemPickerSheet> {
  final _searchCtrl = TextEditingController();
  String? _category;

  static const _categories = [
    (value: null, label: 'All'),
    (value: 'EQUIPMENT', label: 'Equipment'),
    (value: 'COVER_AND_TELA', label: 'Cover & Tela'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<InventoryItem> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return widget.items.where((item) {
      if (_category != null && item.category != _category) return false;
      if (q.isNotEmpty && !item.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        maxChildSize: 0.88,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) {
          final visible = _filtered;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x12,
                  FinSpace.x16,
                  FinSpace.x8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: FinSpace.x12),
                    const Text('Add Inventory Item', style: FinText.title),
                    const SizedBox(height: FinSpace.x12),
                    TextField(
                      controller: _searchCtrl,
                      style: FinText.body,
                      decoration: finInputDecoration(
                        hint: 'Search items...',
                        icon: Icons.search,
                        isDense: true,
                      ).copyWith(
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear,
                                  size: 18,
                                  color: FinColors.muted,
                                ),
                                onPressed: () =>
                                    setState(() => _searchCtrl.clear()),
                              )
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: FinSpace.x8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < _categories.length; i++) ...[
                            if (i > 0) const SizedBox(width: FinSpace.x8),
                            FinFilterPill(
                              label: _categories[i].label,
                              selected: _category == _categories[i].value,
                              onTap: () => setState(
                                () => _category = _categories[i].value,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Hairline(),
              Expanded(
                child: widget.loading
                    ? const SkeletonList(rows: 4)
                    : visible.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(FinSpace.x20),
                            child: EmptyRow(
                              icon: Icons.inventory_2_outlined,
                              title: widget.items.isEmpty
                                  ? 'No more available items'
                                  : 'No matching items',
                              subtitle: widget.items.isEmpty
                                  ? 'All items with available stock have already been added.'
                                  : 'Try a different search or category filter.',
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.all(FinSpace.x16),
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: FinSpace.x8),
                            itemBuilder: (_, index) {
                              final item = visible[index];
                              return Material(
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    FinRadius.row,
                                  ),
                                  side: const BorderSide(
                                    color: FinColors.border,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => widget.onSelect(item),
                                  child: Padding(
                                    padding: const EdgeInsets.all(FinSpace.x12),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                style: FinText.rowTitle,
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Text(
                                                    '₱${item.price} / ${item.unit}',
                                                    style: FinText.meta,
                                                  ),
                                                  const SizedBox(
                                                    width: FinSpace.x8,
                                                  ),
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: FinColors.blueSoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        FinRadius.pill,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      'Avail: ${item.availableQuantity} ${item.unit}',
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: FinColors.blue,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: FinSpace.x8),
                                        const Icon(
                                          Icons.add_circle_outline,
                                          color: FinColors.blue,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}
