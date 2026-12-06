import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'contributions_api.dart';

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

String _val(String? v) {
  final s = (v ?? '').trim();
  return s.isEmpty ? '-' : s;
}

String _fmtDateTime(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '-';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso.length >= 10 ? iso.substring(0, 10) : iso;
  final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final ap = dt.hour < 12 ? 'AM' : 'PM';
  final min = dt.minute.toString().padLeft(2, '0');
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year} $h12:$min $ap';
}

String _fmtDate(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '-';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso;
  return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

pw.TextStyle get _body => const pw.TextStyle(fontSize: 8.5);
pw.TextStyle get _small => const pw.TextStyle(fontSize: 7.5);
pw.TextStyle get _labelStyle =>
    const pw.TextStyle(fontSize: 7, color: PdfColors.grey700);
pw.TextStyle get _sectionStyle =>
    const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
pw.TextStyle get _titleStyle =>
    const pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold);
pw.TextStyle get _companyStyle =>
    const pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold);

pw.Widget _section(String title, List<pw.Widget> children) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.SizedBox(height: 10),
    pw.Text(title, style: _sectionStyle),
    pw.SizedBox(height: 2),
    pw.Container(height: 0.7, color: PdfColors.grey500),
    pw.SizedBox(height: 5),
    ...children,
  ],
);

pw.Widget _infoRow(String label, String? value) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 2.5),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(width: 82, child: pw.Text(label, style: _labelStyle)),
      pw.Expanded(child: pw.Text(_val(value), style: _body)),
    ],
  ),
);

pw.Widget _moneyRow(
  String label,
  String amount, {
  bool bold = false,
}) {
  final style = bold
      ? pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)
      : _body;
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: style),
        pw.Text('PHP ${formatPeso(amount)}', style: style),
      ],
    ),
  );
}

Future<Uint8List> buildContributionReceiptPdf(ContributionRecord r) async {
  final doc = pw.Document();
  final title = r.isVoided
      ? 'CONTRIBUTION RECEIPT (VOIDED)'
      : 'WEEKLY CONTRIBUTION RECEIPT';

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.fromLTRB(22, 20, 22, 20),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Column(
            children: [
              pw.Text('PRIC MPC (2000)', style: _companyStyle),
              pw.SizedBox(height: 2),
              pw.Text('Barangay Pinagdanlayan, Dolores, Quezon', style: _small),
              pw.Text(
                'CDA Reg.: 9520-04002265  |  TIN: 005-343-410-000',
                style: _small,
              ),
              pw.Text(
                'www.hillside-pricmpc.com  |  (042) 5656933 / 0919-0091240',
                style: _small,
              ),
              pw.SizedBox(height: 10),
              pw.Text(title, style: _titleStyle),
              pw.SizedBox(height: 8),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 8,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  border: pw.Border.all(width: 0.6, color: PdfColors.grey500),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Receipt No: ${_val(r.receiptNo)}', style: _body),
                    pw.Text('Status: ${_val(r.status)}', style: _body),
                  ],
                ),
              ),
            ],
          ),
          _section('Member Details', [
            _infoRow('Member Name', r.memberName),
            _infoRow('Email', r.memberEmail),
            _infoRow('Payment Date', _fmtDate(r.paidDate)),
            _infoRow('Covered Week', r.weekLabel),
          ]),
          _section('Allocation Breakdown', [
            _moneyRow('Share Capital (20%)', r.shareCapital),
            _moneyRow('Savings (30%)', r.savings),
            _moneyRow('United Tulong (50%)', r.unitedTulong),
            pw.SizedBox(height: 3),
            pw.Container(height: 0.6, color: PdfColors.grey500),
            pw.SizedBox(height: 3),
            _moneyRow('Total Paid', r.amount, bold: true),
          ]),
          _section('Audit Trail', [
            _infoRow('Recorded By', r.recordedByName),
            _infoRow('Recorded At', _fmtDateTime(r.recordedAt)),
            if (r.notes != null && r.notes!.trim().isNotEmpty)
              _infoRow('Notes', r.notes),
            if (r.isVoided) ...[
              _infoRow('Voided By', r.voidedByName),
              _infoRow('Voided At', _fmtDateTime(r.voidedAt)),
              _infoRow('Void Reason', r.voidReason),
            ],
          ]),
          pw.Spacer(),
          pw.Container(height: 0.5, color: PdfColors.grey400),
          pw.SizedBox(height: 4),
          pw.Text(
            'Official digital receipt generated by PRIC MPC Ugnay System.',
            style: _labelStyle,
            textAlign: pw.TextAlign.center,
          ),
        ],
      ),
    ),
  );

  return doc.save();
}
