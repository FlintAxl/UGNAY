import 'package:flutter/material.dart';

import '../api_client.dart';
import '../logistics_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

class ReturnInspectionScreen extends StatefulWidget {
  final RentalDetail rental;

  const ReturnInspectionScreen({super.key, required this.rental});

  @override
  State<ReturnInspectionScreen> createState() => _ReturnInspectionScreenState();
}

String _fmtQty(double v, bool isPc) {
  if (isPc) return v.round().toString();
  final s = v.toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  if (s.endsWith('0')) return s.substring(0, s.length - 1);
  return s;
}

class _ReturnItemEntry {
  final RentalDetailItem item;
  final TextEditingController returnedCtrl;
  final TextEditingController lostCtrl;
  final TextEditingController damagedCtrl;
  final TextEditingController chargeCtrl;

  _ReturnItemEntry({required this.item})
      : returnedCtrl = TextEditingController(
          text: item.unit == 'pc'
              ? (double.tryParse(item.quantity) ?? 0).toInt().toString()
              : item.quantity,
        ),
        lostCtrl = TextEditingController(text: '0'),
        damagedCtrl = TextEditingController(text: '0'),
        chargeCtrl = TextEditingController(text: '0.00');

  double get totalRented => double.tryParse(item.quantity) ?? 0.0;
  double get returned => double.tryParse(returnedCtrl.text) ?? 0.0;
  double get lost => double.tryParse(lostCtrl.text) ?? 0.0;
  double get damaged => double.tryParse(damagedCtrl.text) ?? 0.0;
  double get charge => double.tryParse(chargeCtrl.text) ?? 0.0;

  bool get isValidCount =>
      (returned + lost + damaged - totalRented).abs() < 0.0001;
}

class _ReturnInspectionScreenState extends State<ReturnInspectionScreen> {
  final _formKey = GlobalKey<FormState>();
  late List<_ReturnItemEntry> _entries;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _entries =
        widget.rental.items.map((i) => _ReturnItemEntry(item: i)).toList();
  }

  @override
  void dispose() {
    for (final e in _entries) {
      e.returnedCtrl.dispose();
      e.lostCtrl.dispose();
      e.damagedCtrl.dispose();
      e.chargeCtrl.dispose();
    }
    super.dispose();
  }

  double get _totalCharges => _entries.fold(0.0, (acc, e) => acc + e.charge);

  Future<void> _showDialogMessage(String title, String message) {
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

  Future<void> _submit({bool overrideWeekend = false}) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    for (final e in _entries) {
      if (!e.isValidCount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${e.item.name}: Returned (${e.returned}) + Lost (${e.lost}) + Damaged (${e.damaged}) must equal rented total (${e.totalRented}).',
            ),
          ),
        );
        return;
      }
      if (e.charge > 0 && (e.lost + e.damaged) == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${e.item.name}: A damage charge requires lost or damaged items.',
            ),
          ),
        );
        return;
      }
    }

    setState(() => _busy = true);
    try {
      final lines = _entries.map((e) {
        return {
          'item_id': e.item.itemId,
          'returned': e.returned,
          'lost': e.lost,
          'damaged': e.damaged,
          'charge': e.charge,
        };
      }).toList();

      await returnRental(
        widget.rental.id,
        lines: lines,
        overrideWeekend: overrideWeekend,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rental return processed successfully!')),
      );
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'WEEKEND_NOT_ALLOWED' && !overrideWeekend) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: const Text('Weekend Return Warning', style: FinText.title),
            content: Text(e.message, style: FinText.body),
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
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Continue Anyway'),
              ),
            ],
          ),
        );
        if (proceed == true) {
          await _submit(overrideWeekend: true);
          return;
        }
      } else {
        await _showDialogMessage('Return Processing Failed', e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _helperPill(String label, VoidCallback onTap) {
    return Material(
      color: FinColors.blueSoft,
      shape: StadiumBorder(
        side: BorderSide(color: FinColors.blue.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_fix_high, size: 14, color: FinColors.blue),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: FinColors.blue,
                ),
              ),
            ],
          ),
        ),
      ),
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
              title: 'Process Return',
              subtitle: widget.rental.rentalNo,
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
                      Container(
                        padding: const EdgeInsets.all(FinSpace.x12),
                        decoration: BoxDecoration(
                          color: FinColors.blueSoft,
                          borderRadius: BorderRadius.circular(FinRadius.row),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: FinColors.blue,
                            ),
                            SizedBox(width: FinSpace.x8),
                            Expanded(
                              child: Text(
                                'Account for all rented items. Any lost or damaged items will be deducted from active stock.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: FinColors.navy,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),
                      for (int i = 0; i < _entries.length; i++) ...[
                        _buildInspectionCard(_entries[i]),
                        const SizedBox(height: FinSpace.x12),
                      ],
                      if (_totalCharges > 0) ...[
                        Container(
                          padding: const EdgeInsets.all(FinSpace.x16),
                          decoration: BoxDecoration(
                            color: FinColors.dangerSoft,
                            borderRadius: BorderRadius.circular(
                              FinRadius.group,
                            ),
                            border: Border.all(
                              color: FinColors.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total Lost/Damaged Charges',
                                style: FinText.rowTitle.copyWith(
                                  color: FinColors.danger,
                                ),
                              ),
                              Money(
                                '₱${_totalCharges.toStringAsFixed(2)}',
                                style: FinText.moneyBig.copyWith(
                                  color: FinColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: FinSpace.x12),
                      ],
                      const SizedBox(height: FinSpace.x8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : () => _submit(),
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.assignment_turned_in),
                          label: Text(
                            _busy ? 'Processing...' : 'Complete Return',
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

  Widget _buildInspectionCard(_ReturnItemEntry entry) {
    final item = entry.item;
    final isPc = item.unit == 'pc';
    final valid = entry.isValidCount;
    final needReturned = entry.totalRented - entry.lost - entry.damaged;
    final needLost = entry.totalRented - entry.returned - entry.damaged;
    final showAllReturned =
        entry.lost > 0 || entry.damaged > 0 || !valid;

    return Container(
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(
          color: valid ? FinColors.border : FinColors.danger,
          width: valid ? 1.0 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(item.name, style: FinText.rowTitle)),
              const SizedBox(width: FinSpace.x8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: FinColors.blueSoft,
                  borderRadius: BorderRadius.circular(FinRadius.pill),
                ),
                child: Text(
                  'Rented: ${item.quantity} ${item.unit}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: FinColors.blue,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: FinSpace.x12),
          const Hairline(),
          const SizedBox(height: FinSpace.x12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: entry.returnedCtrl,
                  enabled: !_busy,
                  style: FinText.body,
                  keyboardType: isPc
                      ? TextInputType.number
                      : const TextInputType.numberWithOptions(decimal: true),
                  decoration: finInputDecoration(
                    label: 'Returned (${item.unit})',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: TextFormField(
                  controller: entry.lostCtrl,
                  enabled: !_busy,
                  style: FinText.body,
                  keyboardType: isPc
                      ? TextInputType.number
                      : const TextInputType.numberWithOptions(decimal: true),
                  decoration: finInputDecoration(
                    label: 'Lost (${item.unit})',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              Expanded(
                child: TextFormField(
                  controller: entry.damagedCtrl,
                  enabled: !_busy,
                  style: FinText.body,
                  keyboardType: isPc
                      ? TextInputType.number
                      : const TextInputType.numberWithOptions(decimal: true),
                  decoration: finInputDecoration(
                    label: 'Damaged (${item.unit})',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          if (showAllReturned || !valid) ...[
            const SizedBox(height: FinSpace.x8),
            Wrap(
              spacing: FinSpace.x8,
              runSpacing: FinSpace.x8,
              children: [
                if (showAllReturned)
                  _helperPill(
                    'All returned',
                    () => setState(() {
                      entry.returnedCtrl.text =
                          _fmtQty(entry.totalRented, isPc);
                      entry.lostCtrl.text = '0';
                      entry.damagedCtrl.text = '0';
                      entry.chargeCtrl.text = '0.00';
                    }),
                  ),
                if (!valid && needReturned >= 0)
                  _helperPill(
                    'Set Returned to ${_fmtQty(needReturned, isPc)}',
                    () => setState(() {
                      entry.returnedCtrl.text = _fmtQty(needReturned, isPc);
                    }),
                  ),
                if (!valid &&
                    needLost > 0.0001 &&
                    entry.returned < entry.totalRented)
                  _helperPill(
                    'Set Lost to ${_fmtQty(needLost, isPc)}',
                    () => setState(() {
                      entry.lostCtrl.text = _fmtQty(needLost, isPc);
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: FinSpace.x12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Loss / Damage Charge (₱)',
                  style: FinText.body,
                ),
              ),
              const SizedBox(width: FinSpace.x8),
              SizedBox(
                width: 140,
                child: TextFormField(
                  controller: entry.chargeCtrl,
                  enabled: !_busy,
                  style: FinText.body,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: finInputDecoration(
                    prefixText: '₱ ',
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          if (!valid) ...[
            const SizedBox(height: FinSpace.x8),
            Text(
              'Count mismatch: Current total is ${_fmtQty(entry.returned + entry.lost + entry.damaged, isPc)} / ${entry.item.quantity} ${item.unit}',
              style: const TextStyle(
                fontSize: 12,
                color: FinColors.danger,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
