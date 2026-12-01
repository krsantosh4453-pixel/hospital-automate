import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'visit_documents.dart';

/// Printable certificates and referral letters, laid out as the web prints
/// them (src/components/documents/ClinicalDocuments.jsx and PrintSheet.jsx):
/// letterhead, title with number and date, facts, text, signature line.
/// Printed in English, as on the web.

const _pageMargin = 40.0;
const _signatureWidth = 200.0;

/// "01 Dec 2026" (web formatPrintDate, en-IN).
String formatPrintDate(DateTime? value) =>
    value == null ? '' : DateFormat('dd MMM yyyy', 'en').format(value);

/// What a certificate states (web CertificateDocument).
String certificateStatement(MedicalCertificate c) {
  final start = formatPrintDate(c.startDate);
  final period = c.endDate != null
      ? '$start to ${formatPrintDate(c.endDate)}'
      : 'from $start';
  return switch (c.kind) {
    'Fitness' =>
      'This is to certify that I have examined the patient and found them '
          'fit to resume normal duties $period.',
    'Sick leave' =>
      'This is to certify that the patient was under my treatment and is '
          'advised rest $period.',
    _ => 'This certificate is issued for the period $period.',
  };
}

/// A medical certificate as a PDF (requirement D10).
Future<Uint8List> certificatePdf(MedicalCertificate c) => _document(
  party: c.party,
  title: 'Medical certificate (${c.kind})',
  reference: 'CERT-${c.id}',
  date: formatPrintDate(c.issuedAt),
  signature: [
    c.doctorName,
    if (c.doctorSpecialization.isNotEmpty) c.doctorSpecialization,
  ],
  body: [
    _facts([('Patient', c.party.patientLine), ('Diagnosis', c.diagnosis)]),
    pw.Text(certificateStatement(c)),
    if (c.remarks.isNotEmpty) pw.Text(c.remarks),
  ],
);

/// A referral letter as a PDF (requirement D11).
Future<Uint8List> referralPdf(Referral r) => _document(
  party: r.party,
  title: 'Referral',
  reference: 'REF-${r.id}',
  date: formatPrintDate(r.createdAt),
  signature: [r.referringDoctorName],
  body: [
    _facts([
      ('To', r.to),
      ('Specialty', r.specialty),
      ('Urgency', r.urgency),
      ('Patient', r.party.patientLine),
    ]),
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'Reason for referral',
          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(r.reason),
      ],
    ),
  ],
);

Future<Uint8List> _document({
  required PrintedParty party,
  required String title,
  required String reference,
  required String date,
  required List<String> signature,
  required List<pw.Widget> body,
}) {
  final doc = pw.Document(title: '$title $reference');
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_pageMargin),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _letterhead(party, title, reference, date),
          pw.SizedBox(height: 16),
          for (final w in body) ...[w, pw.SizedBox(height: 12)],
          if (signature.any((s) => s.isNotEmpty)) _signature(signature),
        ],
      ),
    ),
  );
  return doc.save();
}

pw.Widget _letterhead(
  PrintedParty party,
  String title,
  String reference,
  String date,
) => pw.Container(
  padding: const pw.EdgeInsets.only(bottom: 8),
  decoration: const pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(width: 2)),
  ),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              party.hospitalName.isEmpty ? 'Hospital' : party.hospitalName,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
            if (party.hospitalAddress.isNotEmpty)
              pw.Text(
                party.hospitalAddress,
                style: const pw.TextStyle(fontSize: 9),
              ),
          ],
        ),
      ),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            title.toUpperCase(),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('No. $reference', style: const pw.TextStyle(fontSize: 9)),
          if (date.isNotEmpty)
            pw.Text('Date: $date', style: const pw.TextStyle(fontSize: 9)),
        ],
      ),
    ],
  ),
);

/// Label/value rows; empty values are left out (web PrintedFacts).
pw.Widget _facts(List<(String, String)> rows) => pw.Table(
  columnWidths: const {0: pw.IntrinsicColumnWidth(), 1: pw.FlexColumnWidth()},
  children: [
    for (final (label, value) in rows)
      if (value.trim().isNotEmpty)
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.only(right: 12, bottom: 4),
              child: pw.Text(
                label,
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Text(value),
            ),
          ],
        ),
  ],
);

pw.Widget _signature(List<String> lines) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 40),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.end,
    children: [
      pw.Container(
        width: _signatureWidth,
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide()),
        ),
        child: pw.Column(
          children: [
            for (final line in lines)
              if (line.isNotEmpty)
                pw.Text(line, style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    ],
  ),
);
