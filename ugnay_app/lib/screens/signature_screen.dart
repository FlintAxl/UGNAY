import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../logistics_api.dart';
import '../signature_pad.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

/// Full-screen contract review + e-signature.
/// The borrower sees exactly what they agree to (items, total, down payment, due date,
/// terms) and then signs in the pad at the bottom.
class SignatureScreen extends StatefulWidget {
  final RentalDetail rental;

  const SignatureScreen({super.key, required this.rental});

  @override
  State<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends State<SignatureScreen> {
  final List<List<Offset>> _strokes = [];
  Size _padSize = const Size(400, 140); // updated from the pad's real size
  TermsData? _terms;
  String? _termsError;
  bool _agreed = false;
  bool _busy = false;

  RentalDetail get r => widget.rental;

  @override
  void initState() {
    super.initState();
    _loadTerms();
  }

  Future<void> _loadTerms() async {
    setState(() => _termsError = null);
    try {
      final t = await getLogisticsTerms();
      if (mounted) setState(() => _terms = t);
    } on ApiException catch (e) {
      if (mounted) setState(() => _termsError = e.message);
    }
  }

  int get _pointCount => _strokes.fold<int>(0, (n, s) => n + s.length);

  void _clear() => setState(() => _strokes.clear());

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Due date shown to the borrower: end of the 3rd day after pick-up.
  String _dueText(String pickupIso) {
    try {
      final dt = DateTime.parse(pickupIso).toLocal().add(const Duration(days: 3));
      return '${formatDisplayDate(dt.toIso8601String())} (end of day)';
    } catch (_) {
      return '3 days after pick-up';
    }
  }

  /// Renders the strokes at 3x the pad's size on a white background.
  Future<Uint8List> _exportPng() => exportSignaturePng(_padSize, _strokes);

  Future<void> _submit() async {
    if (_terms == null) {
      _snack('The terms could not be loaded yet. Tap Retry first.');
      return;
    }
    if (!_agreed) {
      _snack('The borrower must agree to the terms.');
      return;
    }
    if (_pointCount < 15) {
      _snack('Please sign inside the box.');
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await _exportPng();
      await signRental(r.id, agreed: true, imageBytes: bytes);
      if (!mounted) return;
      _snack('Signature recorded.');
      Navigator.pop(context, true);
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
          title: const Text('Signature failed', style: FinText.title),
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

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: FinText.meta.copyWith(fontSize: 13)),
          ),
          Expanded(
            child: Text(
              value,
              style: FinText.body.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _moneyRow(String label, String amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: FinText.body.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          Money(
            amount,
            style: bold
                ? FinText.money.copyWith(color: FinColors.navy)
                : FinText.money.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: FinSpace.x12),
      padding: const EdgeInsets.all(FinSpace.x16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(FinRadius.group),
        border: Border.all(color: FinColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: FinText.rowTitle),
          const SizedBox(height: FinSpace.x12),
          const Hairline(),
          const SizedBox(height: FinSpace.x8),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borrower = (r.memberName != null && r.memberName!.isNotEmpty)
        ? '${r.borrowerName} (member: ${r.memberName})'
        : r.borrowerName;

    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: FinColors.page,
        body: Column(
          children: [
            FinAppBar(
              title: 'Contract & Signature',
              subtitle: r.rentalNo,
              onBack: _busy ? () {} : null,
            ),
            if (_busy)
              const LinearProgressIndicator(
                minHeight: 2,
                color: FinColors.blue,
                backgroundColor: FinColors.blueSoft,
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x12,
                  FinSpace.x16,
                  FinSpace.x16,
                ),
                children: [
                  _card('Rental summary', [
                    _row('Borrower', borrower),
                    _row('Venue', r.venue),
                    _row('Pick-up', formatDisplayDateTime(r.pickupAt)),
                    _row('Return by', _dueText(r.pickupAt)),
                  ]),
                  _card('Items (${r.items.length})', [
                    for (final i in r.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    i.name,
                                    style: FinText.body.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${i.quantity} ${i.unit} × ₱${i.unitPrice}',
                                    style: FinText.meta,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: FinSpace.x8),
                            Money('₱${i.amount}'),
                          ],
                        ),
                      ),
                    const SizedBox(height: FinSpace.x8),
                    const Hairline(),
                    const SizedBox(height: FinSpace.x8),
                    _moneyRow('Total rental', '₱${r.rentalCost}', bold: true),
                    _moneyRow('50% down payment', '₱${r.minDownPayment}'),
                    const SizedBox(height: 6),
                    const Text(
                      'Late return: 1% of the total rental cost per day after the due date. '
                      'Lost or damaged items are charged to the borrower.',
                      style: FinText.meta,
                    ),
                  ]),
                  _card('Terms & conditions', [
                    if (_terms != null)
                      for (int i = 0; i < _terms!.terms.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            '${i + 1}. ${_terms!.terms[i]}',
                            style: FinText.body.copyWith(fontSize: 13),
                          ),
                        )
                    else if (_termsError != null) ...[
                      Text(
                        _termsError!,
                        style: FinText.body.copyWith(color: FinColors.danger),
                      ),
                      const SizedBox(height: FinSpace.x8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: FinColors.blue,
                          side: const BorderSide(color: FinColors.blue),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(FinRadius.row),
                          ),
                        ),
                        onPressed: _loadTerms,
                        child: const Text('Retry'),
                      ),
                    ] else
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(FinSpace.x12),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                  ]),
                ],
              ),
            ),

            // ---- Fixed signing panel (outside the list, so drawing never scrolls) ----
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: FinColors.border)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0F111827),
                    blurRadius: 12,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    FinSpace.x16,
                    FinSpace.x8,
                    FinSpace.x16,
                    FinSpace.x12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CheckboxListTile(
                        value: _agreed,
                        onChanged: (_terms == null || _busy)
                            ? null
                            : (v) => setState(() => _agreed = v ?? false),
                        title: Text(
                          'The borrower has read and agrees to the terms above.',
                          style: FinText.body.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Borrower signature',
                            style: FinText.rowTitle,
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: FinColors.muted,
                            ),
                            onPressed: _busy ? null : _clear,
                            icon: const Icon(Icons.clear, size: 16),
                            label: const Text('Clear'),
                          ),
                        ],
                      ),
                      Container(
                        height: 140,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(FinRadius.row),
                          border: Border.all(
                            color: _strokes.isNotEmpty
                                ? FinColors.blue
                                : FinColors.border,
                            width: 1.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(FinRadius.row),
                          child: LayoutBuilder(
                            builder: (context, c) {
                              _padSize = Size(c.maxWidth, c.maxHeight);
                              return GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: _busy
                                    ? null
                                    : (d) => setState(
                                          () => _strokes.add([d.localPosition]),
                                        ),
                                onPanUpdate: _busy
                                    ? null
                                    : (d) => setState(
                                          () =>
                                              _strokes.last.add(d.localPosition),
                                        ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CustomPaint(
                                      painter: SignaturePainter(_strokes),
                                    ),
                                    if (_strokes.isEmpty)
                                      Center(
                                        child: IgnorePointer(
                                          child: Text(
                                            'Sign here',
                                            style: FinText.meta.copyWith(
                                              color: FinColors.faint,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: FinSpace.x12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: FinColors.muted,
                                side: const BorderSide(color: FinColors.border),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    FinRadius.row,
                                  ),
                                ),
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: FinSpace.x12),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: FinColors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    FinRadius.row,
                                  ),
                                ),
                              ),
                              onPressed: _busy ? null : _submit,
                              icon: _busy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.check, size: 18),
                              label: Text(
                                _busy ? 'Saving...' : 'Confirm signature',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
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
}
