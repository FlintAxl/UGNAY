import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../api_client.dart';
import '../logistics_api.dart';
import '../rental_pdf.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import 'return_inspection_screen.dart';
import 'signature_screen.dart';

class RentalDetailScreen extends StatefulWidget {
  final String id;

  const RentalDetailScreen({super.key, required this.id});

  @override
  State<RentalDetailScreen> createState() => _RentalDetailScreenState();
}

class _RentalDetailScreenState extends State<RentalDetailScreen> {
  RentalDetail? _rental;
  Object? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final r = await getRentalDetail(widget.id);
      if (!mounted) return;
      setState(() {
        _rental = r;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_rental == null) {
        setState(() {
          _error = e;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _message(String title, String text) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title, style: FinText.title),
        content: Text(text, style: FinText.body),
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

  Future<void> _recordPayment(RentalDetail r) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final balanceNum = double.tryParse(r.balance) ?? 0.0;
    final minDownNum = double.tryParse(r.minDownPayment) ?? 0.0;
    final totalPaidNum = double.tryParse(r.totalPaid) ?? 0.0;
    final remainingDown = minDownNum - totalPaidNum;
    final showHalfChip = r.status == 'DRAFT' &&
        remainingDown > 0.009 &&
        remainingDown < balanceNum - 0.009;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Record Payment', style: FinText.title),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Outstanding balance', style: FinText.meta),
                    Money(
                      '₱${r.balance}',
                      style: FinText.money.copyWith(color: FinColors.navy),
                    ),
                  ],
                ),
                if (r.status == 'DRAFT') ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Required 50% deposit', style: FinText.meta),
                      Money(
                        '₱${r.minDownPayment}',
                        style: FinText.meta.copyWith(
                          fontWeight: FontWeight.w600,
                          color: FinColors.blue,
                        ),
                      ),
                    ],
                  ),
                ],
                if (balanceNum > 0) ...[
                  const SizedBox(height: FinSpace.x12),
                  Wrap(
                    spacing: FinSpace.x8,
                    runSpacing: FinSpace.x8,
                    children: [
                      if (showHalfChip)
                        _QuickFillPill(
                          label:
                              '50% Deposit (₱${remainingDown.toStringAsFixed(2)})',
                          onTap: () {
                            amountController.text =
                                remainingDown.toStringAsFixed(2);
                          },
                        ),
                      _QuickFillPill(
                        label:
                            'Full Balance (₱${balanceNum.toStringAsFixed(2)})',
                        onTap: () {
                          amountController.text = balanceNum.toStringAsFixed(2);
                        },
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: FinSpace.x12),
                TextFormField(
                  controller: amountController,
                  style: FinText.body,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: finInputDecoration(
                    label: 'Amount (₱)',
                    prefixText: '₱ ',
                  ),
                  validator: (val) {
                    final v = double.tryParse(val ?? '');
                    if (v == null || v <= 0) return 'Enter a valid amount';
                    if (v > balanceNum + 0.001) {
                      return 'Cannot exceed balance (₱${r.balance})';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: FinSpace.x12),
                TextFormField(
                  controller: noteController,
                  style: FinText.body,
                  decoration: finInputDecoration(label: 'Note (optional)'),
                  maxLength: 200,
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
            child: const Text('Save Payment'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final amt = double.tryParse(amountController.text) ?? 0.0;
    setState(() => _busy = true);
    try {
      await addRentalPayment(r.id, amount: amt, note: noteController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment of ₱${amt.toStringAsFixed(2)} recorded'),
        ),
      );
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) await _message('Payment Failed', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _releaseRental(
    RentalDetail r, {
    bool overrideWeekend = false,
  }) async {
    if (!overrideWeekend) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Release Rental Items', style: FinText.title),
          content: Text(
            'Confirm release of ${r.itemCount} item(s) to ${r.borrowerName}?\n\n'
            'Pickup date will start the 3-day rental period.',
            style: FinText.body,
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Release'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _busy = true);
    try {
      await releaseRental(r.id, overrideWeekend: overrideWeekend);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rental ${r.rentalNo} released successfully!')),
      );
      await _load(silent: true);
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
            title: const Text('Weekend Release Warning', style: FinText.title),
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
          await _releaseRental(r, overrideWeekend: true);
          return;
        }
      } else {
        await _message('Could not release', e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelRental(RentalDetail r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Cancel Rental', style: FinText.title),
        content: Text(
          'Are you sure you want to cancel rental ${r.rentalNo} for ${r.borrowerName}?',
          style: FinText.body,
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: FinColors.muted),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Rental'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FinRadius.row),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Rental'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await cancelRental(r.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rental ${r.rentalNo} cancelled')),
      );
      await _load(silent: true);
    } on ApiException catch (e) {
      if (mounted) await _message('Could not cancel', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Uint8List?> _buildReceipt(RentalDetail r) async {
    Uint8List? signatureImage;
    final url = r.signature?.url ?? '';
    if (url.isNotEmpty) {
      signatureImage = await fetchRentalSignatureBytes(url);
      if (signatureImage == null) {
        await _message(
          'Signature unavailable',
          'Could not load the borrower signature. Check your connection and try again.',
        );
        return null;
      }
    }
    return buildRentalReceiptPdf(r, signatureImage: signatureImage);
  }

  Future<void> _printReceipt(RentalDetail r) async {
    setState(() => _busy = true);
    try {
      final bytes = await _buildReceipt(r);
      if (bytes == null) return;
      await Printing.layoutPdf(
        onLayout: (format) async => bytes,
        name: 'Receipt-${r.rentalNo}.pdf',
      );
    } catch (e) {
      if (mounted) await _message('Could not print receipt', '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveReceipt(RentalDetail r) async {
    setState(() => _busy = true);
    try {
      final bytes = await _buildReceipt(r);
      if (bytes == null) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Receipt-${r.rentalNo}.pdf',
      );
    } catch (e) {
      if (mounted) await _message('Could not save receipt', '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _sectionCard({required Widget child}) {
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

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: FinColors.blue),
          const SizedBox(width: FinSpace.x8),
          SizedBox(
            width: 96,
            child: Text(label, style: FinText.meta.copyWith(fontSize: 13)),
          ),
          Expanded(child: Text(value, style: FinText.body)),
        ],
      ),
    );
  }

  Widget _heroFinancialCard(RentalDetail r, bool hasBalance) {
    final penaltyNum = double.tryParse(r.penalty) ?? 0;
    final otherNum = double.tryParse(r.otherCharges) ?? 0;
    final paidNum = double.tryParse(r.totalPaid) ?? 0;
    final minDownNum = double.tryParse(r.minDownPayment) ?? 0;
    final downMet = paidNum >= minDownNum;

    return Container(
      padding: const EdgeInsets.all(FinSpace.x20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: FinColors.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(FinRadius.group),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                r.rentalNo.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                  letterSpacing: 0.8,
                ),
              ),
              StatusPill(_statusLabel(r.status), tone: _statusTone(r.status)),
            ],
          ),
          const SizedBox(height: FinSpace.x16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Due',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₱${r.totalDue}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Balance Remaining',
                      style: TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '₱${r.balance}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (!hasBalance) ...[
                      const SizedBox(height: 6),
                      const StatusPill(
                        'Paid in full',
                        tone: StatusTone.success,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 22),
          _heroBreakdownRow('Rental Cost', '₱${r.rentalCost}'),
          if (penaltyNum > 0)
            _heroBreakdownRow('Late Penalty (${r.daysLate}d)', '₱${r.penalty}'),
          if (otherNum > 0)
            _heroBreakdownRow('Damage/Lost Charges', '₱${r.otherCharges}'),
          _heroBreakdownRow('Total Paid', '₱${r.totalPaid}'),
          if (r.status == 'DRAFT') ...[
            const SizedBox(height: FinSpace.x12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(FinRadius.pill),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    downMet
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      downMet
                          ? '50% deposit met (₱${r.minDownPayment})'
                          : '50% deposit required: ₱${r.minDownPayment}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroBreakdownRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: Colors.white70),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _stickyActionBar(RentalDetail r, bool hasBalance) {
    final showDraft = r.status == 'DRAFT';
    final showRelease = r.status == 'RELEASED';
    final showSettle = r.status == 'RETURNED' && hasBalance;
    if (!showDraft && !showRelease && !showSettle) return null;

    Widget content;
    if (showDraft) {
      final releaseBtn = FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: FinColors.blue,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FinRadius.row),
          ),
        ),
        onPressed: _busy ? null : () => _releaseRental(r),
        icon: const Icon(Icons.output, size: 18),
        label: const Text(
          'Release Items',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      );

      if (r.signature == null) {
        content = Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: FinColors.blueSoft,
                  foregroundColor: FinColors.blue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        final ok = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            fullscreenDialog: true,
                            builder: (_) => SignatureScreen(rental: r),
                          ),
                        );
                        if (ok == true) _load(silent: true);
                      },
                icon: const Icon(Icons.draw_outlined, size: 18),
                label: const Text(
                  'Sign Contract',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: releaseBtn),
          ],
        );
      } else {
        content = SizedBox(width: double.infinity, child: releaseBtn);
      }
    } else if (showRelease) {
      content = SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.blue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FinRadius.row),
            ),
          ),
          onPressed: _busy
              ? null
              : () async {
                  final ok = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReturnInspectionScreen(rental: r),
                    ),
                  );
                  if (ok == true) _load(silent: true);
                },
          icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
          label: const Text(
            'Process Return',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    } else {
      content = SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: FinColors.blue,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FinRadius.row),
            ),
          ),
          onPressed: _busy ? null : () => _recordPayment(r),
          icon: const Icon(Icons.payments_outlined, size: 18),
          label: const Text(
            'Settle Remaining Balance',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return Container(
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
            FinSpace.x12,
            FinSpace.x16,
            FinSpace.x12,
          ),
          child: content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _rental;
    final hasBalance = r != null && (double.tryParse(r.balance) ?? 0) > 0;
    final canCancel = r != null &&
        r.status == 'DRAFT' &&
        ((double.tryParse(r.totalPaid) ?? 0) == 0);
    final actionBar = r != null ? _stickyActionBar(r, hasBalance) : null;

    return Scaffold(
      backgroundColor: FinColors.page,
      body: Column(
        children: [
          FinAppBar(
            title: r?.rentalNo ?? 'Rental Details',
            subtitle: r != null
                ? formatDisplayDate(r.pickupAt)
                : (_loading ? 'Loading…' : null),
            actions: [
              IconButton(
                icon: const Icon(Icons.print_outlined, color: FinColors.ink),
                tooltip: 'Print receipt',
                onPressed: _busy || r == null ? null : () => _printReceipt(r),
              ),
              IconButton(
                icon: const Icon(Icons.download_outlined, color: FinColors.ink),
                tooltip: 'Save receipt PDF',
                onPressed: _busy || r == null ? null : () => _saveReceipt(r),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, color: FinColors.ink),
                tooltip: 'Refresh',
                onPressed: _busy ? null : () => _load(silent: r != null),
              ),
              if (canCancel)
                PopupMenuButton<String>(
                  tooltip: 'Rental actions',
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  enabled: !_busy,
                  icon: const Icon(Icons.more_vert, color: FinColors.ink),
                  onSelected: (value) {
                    if (value == 'cancel') _cancelRental(r);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(
                            Icons.cancel_outlined,
                            size: 18,
                            color: FinColors.danger,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Cancel rental',
                            style: TextStyle(color: FinColors.danger),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (_busy)
            const LinearProgressIndicator(
              minHeight: 2,
              color: FinColors.blue,
              backgroundColor: FinColors.blueSoft,
            ),
          Expanded(child: _buildBody()),
          ?actionBar,
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _rental == null) {
      return const SkeletonList(rows: 5);
    }
    if (_error != null && _rental == null) {
      return Padding(
        padding: const EdgeInsets.all(FinSpace.x16),
        child: Center(
          child: EmptyRow(
            icon: Icons.cloud_off_outlined,
            title: 'Could not load rental',
            subtitle: _error.toString(),
            action: FilledButton.icon(
              onPressed: () => _load(),
              style: FilledButton.styleFrom(
                backgroundColor: FinColors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(FinRadius.row),
                ),
              ),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ),
        ),
      );
    }

    final r = _rental!;
    final hasBalance = (double.tryParse(r.balance) ?? 0) > 0;

    return RefreshIndicator(
      color: FinColors.blue,
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          FinSpace.x16,
          FinSpace.x12,
          FinSpace.x16,
          FinSpace.x24,
        ),
        children: [
          _heroFinancialCard(r, hasBalance),
          if (r.isOverdue) ...[
            const SizedBox(height: FinSpace.x12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: FinColors.dangerSoft,
                borderRadius: BorderRadius.circular(FinRadius.row),
                border: Border.all(
                  color: FinColors.danger.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: FinColors.danger,
                  ),
                  const SizedBox(width: FinSpace.x8),
                  Expanded(
                    child: Text(
                      'OVERDUE: ${r.daysLate} day(s) late · Penalty: ₱${r.penalty}',
                      style: const TextStyle(
                        color: FinColors.danger,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FinSpace.x12),

          // Borrower & Event Card
          _sectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Borrower & Event', style: FinText.rowTitle),
                const SizedBox(height: FinSpace.x12),
                const Hairline(),
                const SizedBox(height: FinSpace.x8),
                _infoRow(Icons.person_outline, 'Borrower', r.borrowerName),
                if (r.borrowerPhone != null && r.borrowerPhone!.isNotEmpty)
                  _infoRow(Icons.phone_outlined, 'Phone', r.borrowerPhone!),
                if (r.memberName != null && r.memberName!.isNotEmpty)
                  _infoRow(Icons.badge_outlined, 'Member', r.memberName!),
                if (r.referredBy != null && r.referredBy!.isNotEmpty)
                  _infoRow(
                    Icons.handshake_outlined,
                    'Referred By',
                    r.referredBy!,
                  ),
                _infoRow(Icons.location_on_outlined, 'Venue', r.venue),
                _infoRow(
                  Icons.schedule_outlined,
                  'Pickup At',
                  formatDisplayDateTime(r.pickupAt),
                ),
                _infoRow(
                  Icons.event_outlined,
                  'Due At',
                  formatDisplayDateTime(r.dueAt),
                ),
                if (r.releasedAt != null)
                  _infoRow(
                    Icons.output,
                    'Released',
                    formatDisplayDateTime(r.releasedAt),
                  ),
                if (r.returnedAt != null)
                  _infoRow(
                    Icons.input,
                    'Returned',
                    formatDisplayDateTime(r.returnedAt),
                  ),
                if (r.preparedByName != null)
                  _infoRow(
                    Icons.edit_note,
                    'Prepared By',
                    r.preparedByName!,
                  ),
              ],
            ),
          ),
          const SizedBox(height: FinSpace.x12),

          // Items Card
          _sectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Items (${r.items.length})', style: FinText.rowTitle),
                const SizedBox(height: FinSpace.x12),
                const Hairline(),
                for (var i = 0; i < r.items.length; i++) ...[
                  if (i > 0) const Hairline(),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                r.items[i].name,
                                style: FinText.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: FinSpace.x8),
                            Money('₱${r.items[i].amount}'),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${r.items[i].quantity} ${r.items[i].unit} @ ₱${r.items[i].unitPrice} / ${r.items[i].unit}',
                          style: FinText.meta,
                        ),
                        if (r.status == 'RETURNED') ...[
                          const SizedBox(height: 4),
                          Text(
                            'Returned: ${r.items[i].returned} · Lost: ${r.items[i].lost} · Damaged: ${r.items[i].damaged}'
                            '${(double.tryParse(r.items[i].charge) ?? 0) > 0 ? ' (Charge: ₱${r.items[i].charge})' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: (double.tryParse(r.items[i].lost) ?? 0) >
                                          0 ||
                                      (double.tryParse(r.items[i].damaged) ??
                                              0) >
                                          0
                                  ? FinColors.danger
                                  : FinColors.success,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: FinSpace.x12),

          // Payments History Card
          _sectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Payment History (${r.payments.length})',
                      style: FinText.rowTitle,
                    ),
                    if (hasBalance && r.status != 'CANCELLED')
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: FinColors.blue,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _busy ? null : () => _recordPayment(r),
                        icon: const Icon(Icons.add, size: 17),
                        label: const Text(
                          'Add Payment',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: FinSpace.x12),
                const Hairline(),
                const SizedBox(height: FinSpace.x8),
                if (r.payments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'No payments recorded yet.',
                      style: FinText.meta,
                    ),
                  )
                else
                  for (var i = 0; i < r.payments.length; i++) ...[
                    if (i > 0) const Hairline(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.payments[i].kind.replaceAll('_', ' '),
                                  style: FinText.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${formatDisplayDateTime(r.payments[i].at)}'
                                  '${r.payments[i].receivedByName != null ? ' · by ${r.payments[i].receivedByName}' : ''}',
                                  style: FinText.meta,
                                ),
                                if (r.payments[i].note != null &&
                                    r.payments[i].note!.isNotEmpty)
                                  Text(
                                    'Note: ${r.payments[i].note}',
                                    style: FinText.meta,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: FinSpace.x8),
                          Money(
                            '₱${r.payments[i].amount}',
                            style: FinText.money.copyWith(
                              color: FinColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: FinSpace.x12),

          // Borrower Signature Card
          _sectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Contract & Signature', style: FinText.rowTitle),
                const SizedBox(height: FinSpace.x12),
                const Hairline(),
                const SizedBox(height: FinSpace.x12),
                if (r.signature == null)
                  const Text('Not signed yet.', style: FinText.meta)
                else ...[
                  Text(
                    'Signed by ${r.signature!.signedByName} on ${formatDisplayDateTime(r.signature!.signedAt)} (Terms v${r.signature!.termsVersion})',
                    style: FinText.meta,
                  ),
                  const SizedBox(height: FinSpace.x12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(FinSpace.x8),
                    decoration: BoxDecoration(
                      color: FinColors.skeleton,
                      borderRadius: BorderRadius.circular(FinRadius.row),
                      border: Border.all(color: FinColors.border),
                    ),
                    child: Image.network(
                      r.signature!.url,
                      height: 120,
                      fit: BoxFit.contain,
                      errorBuilder: (ctx, err, stack) => const Center(
                        child: Text(
                          'Signature preview unavailable',
                          style: FinText.meta,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickFillPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickFillPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: FinColors.blueSoft,
      shape: StadiumBorder(
        side: BorderSide(color: FinColors.blue.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: FinColors.blue,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
