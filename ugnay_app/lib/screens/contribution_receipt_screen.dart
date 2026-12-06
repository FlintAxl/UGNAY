import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../contribution_pdf.dart';
import '../contributions_api.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';

const _months = [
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

String _fmtDate(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

String _fmtDateTime(String iso) {
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final ap = dt.hour < 12 ? 'AM' : 'PM';
  final min = dt.minute.toString().padLeft(2, '0');
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} $h12:$min $ap';
}

class ContributionReceiptScreen extends StatefulWidget {
  final ContributionRecord record;
  final bool canVoid;

  const ContributionReceiptScreen({
    super.key,
    required this.record,
    this.canVoid = false,
  });

  @override
  State<ContributionReceiptScreen> createState() =>
      _ContributionReceiptScreenState();
}

class _ContributionReceiptScreenState extends State<ContributionReceiptScreen> {
  late ContributionRecord _record;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _record = widget.record;
  }

  Future<Uint8List> _buildPdf() => buildContributionReceiptPdf(_record);

  Future<void> _printPdf() async {
    try {
      await Printing.layoutPdf(
        name: '${_record.receiptNo}.pdf',
        onLayout: (_) => _buildPdf(),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not print receipt: $e')),
      );
    }
  }

  Future<void> _sharePdf() async {
    try {
      final bytes = await _buildPdf();
      await Printing.sharePdf(
        bytes: bytes,
        filename: '${_record.receiptNo}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not export PDF: $e')),
      );
    }
  }

  Future<void> _confirmVoid() async {
    final ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Void Contribution Receipt', style: FinText.title),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Voiding ${_record.receiptNo} (₱${formatPeso(_record.amount)}) will remove it from ${_record.memberName}\'s balances and reopen ${_record.weekLabel}.',
                style: FinText.meta,
              ),
              const SizedBox(height: FinSpace.x12),
              TextFormField(
                controller: ctrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Reason for voiding',
                  hintText: 'e.g. Wrong amount entered',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(FinRadius.row),
                  ),
                ),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.length < 3) return 'Enter at least 3 characters';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FinColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, ctrl.text.trim());
              }
            },
            child: const Text('Void Receipt'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final updated = await voidContribution(_record.id, reason);
      if (!mounted) return;
      setState(() {
        _record = updated;
        _busy = false;
        _changed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Receipt ${updated.receiptNo} voided.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _record;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        backgroundColor: FinColors.page,
        body: Column(
          children: [
            FinAppBar(
              title: 'Receipt',
              subtitle: r.receiptNo,
              onBack: () => Navigator.pop(context, _changed),
              actions: [
                IconButton(
                  tooltip: 'Print PDF',
                  icon: const Icon(Icons.print_outlined, color: FinColors.ink),
                  onPressed: _busy ? null : _printPdf,
                ),
                IconButton(
                  tooltip: 'Save / Share PDF',
                  icon: const Icon(
                    Icons.picture_as_pdf_outlined,
                    color: FinColors.blue,
                  ),
                  onPressed: _busy ? null : _sharePdf,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  FinSpace.x16,
                  FinSpace.x16,
                  FinSpace.x16,
                  FinSpace.x24,
                ),
                children: [
                  Container(
                    padding: const EdgeInsets.all(FinSpace.x20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(FinRadius.group),
                      border: Border.all(color: FinColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'PRIC MULTIPURPOSE COOPERATIVE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.5,
                                      color: FinColors.blue,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(r.receiptNo, style: FinText.title),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Paid ${_fmtDate(r.paidDate)}',
                                    style: FinText.meta,
                                  ),
                                ],
                              ),
                            ),
                            StatusPill(
                              r.isVoided ? 'Voided' : 'Posted',
                              tone: r.isVoided
                                  ? StatusTone.danger
                                  : StatusTone.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: FinSpace.x20),
                        Container(
                          padding: const EdgeInsets.all(FinSpace.x16),
                          decoration: BoxDecoration(
                            color: r.isVoided
                                ? FinColors.dangerSoft
                                : FinColors.blueSoft,
                            borderRadius: BorderRadius.circular(FinRadius.row),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'TOTAL CONTRIBUTION',
                                style: FinText.label.copyWith(
                                  color: r.isVoided
                                      ? FinColors.danger
                                      : FinColors.navy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '₱${formatPeso(r.amount)}',
                                style: FinText.numeral.copyWith(
                                  color: r.isVoided
                                      ? FinColors.danger
                                      : FinColors.navy,
                                  decoration: r.isVoided
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: FinSpace.x20),
                        const Hairline(),
                        const SizedBox(height: FinSpace.x16),
                        _kvRow('Member', r.memberName),
                        _kvRow('Covered Week', r.weekLabel),
                        _kvRow('Recorded By', r.recordedByName),
                        _kvRow('Recorded At', _fmtDateTime(r.recordedAt)),
                        if (r.notes != null && r.notes!.trim().isNotEmpty)
                          _kvRow('Notes', r.notes!),
                      ],
                    ),
                  ),
                  const SectionLabel('Allocation Breakdown (20 / 30 / 50)'),
                  ListGroup(
                    children: [
                      _splitRow(
                        'Share Capital',
                        '20% equity contribution',
                        r.shareCapital,
                        const Color(0xFF4F46E5),
                      ),
                      _splitRow(
                        'Savings',
                        '30% member savings deposit',
                        r.savings,
                        FinColors.success,
                      ),
                      _splitRow(
                        'United Tulong',
                        '50% mutual aid fund',
                        r.unitedTulong,
                        const Color(0xFFD97706),
                      ),
                    ],
                  ),
                  if (r.isVoided) ...[
                    const SectionLabel('Void Details'),
                    ListGroup(
                      children: [
                        ListRow(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _kvRow('Voided By', r.voidedByName ?? '-'),
                              if (r.voidedAt != null)
                                _kvRow('Voided At', _fmtDateTime(r.voidedAt!)),
                              _kvRow('Reason', r.voidReason ?? '-'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: FinSpace.x20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _printPdf,
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: const Text('Print'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(FinRadius.row),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: FinSpace.x12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _sharePdf,
                          icon: const Icon(Icons.download_outlined, size: 18),
                          label: const Text('Save PDF'),
                          style: FilledButton.styleFrom(
                            backgroundColor: FinColors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(FinRadius.row),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.canVoid && !r.isVoided) ...[
                    const SizedBox(height: FinSpace.x12),
                    TextButton.icon(
                      onPressed: _busy ? null : _confirmVoid,
                      icon: const Icon(
                        Icons.cancel_outlined,
                        size: 18,
                        color: FinColors.danger,
                      ),
                      label: const Text(
                        'Void Mistaken Receipt',
                        style: TextStyle(
                          color: FinColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: FinSpace.x8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(label, style: FinText.meta),
          ),
          Expanded(
            child: Text(
              value,
              style: FinText.body.copyWith(fontWeight: FontWeight.w500),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _splitRow(String title, String subtitle, String amount, Color accent) {
    return ListRow(
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: FinSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: FinText.rowTitle),
                Text(subtitle, style: FinText.meta),
              ],
            ),
          ),
          Text('₱${formatPeso(amount)}', style: FinText.money),
        ],
      ),
    );
  }
}
