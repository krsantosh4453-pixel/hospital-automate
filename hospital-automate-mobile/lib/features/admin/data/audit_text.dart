// Human text for audit actions, ported from the web's utils/activityText.js
// so both apps describe the same event in the same words.

/// Record types in audit action names ("clinical.vitalsign.create").
const _subjects = {
  'patient': 'Patient',
  'vitalsign': 'Vital signs',
  'diagnosis': 'Diagnosis',
  'clinicalnote': 'Clinical note',
  'serviceorder': 'Service order',
  'prescription': 'Prescription',
  'sale': 'Pharmacy sale',
  'invoice': 'Invoice',
  'payment': 'Payment',
  'refund': 'Refund',
  'advance': 'Advance',
  'admission': 'Admission',
  'appointment': 'Appointment',
  'visit': 'Visit',
  'labtest': 'Lab test',
  'labresult': 'Lab result',
  'maradministration': 'Medicine dose',
  'mar': 'Medicine order',
  'purchaseorder': 'Purchase order',
  'purchaserequisition': 'Requisition',
  'stockissue': 'Stock issue',
  'document': 'Document',
  'discharge_summary': 'Discharge summary',
  'staff': 'Staff',
  'hospital': 'Hospital',
  'break_glass': 'Emergency access',
  'staff_login': 'Staff sign-in',
  'record': 'Consent',
  'share': 'Record share',
  'discharge_draft': 'AI discharge draft',
};

/// What happened: the last part of the action name.
const _verbs = {
  'create': 'created',
  'update': 'updated',
  'delete': 'deleted',
  'entered_in_error': 'removed (entered in error)',
  'read': 'viewed',
  'list': 'listed',
  'success': 'succeeded',
  'failed': 'failed',
  'finalize': 'finalized',
  'approved': 'approved',
  'rejected': 'rejected',
  'ordered': 'ordered',
  'cancelled': 'cancelled',
  'cancel': 'cancelled',
  'administered': 'given',
  'held': 'held',
  'refused': 'refused',
  'missed': 'missed',
  'excluded': 'excluded',
  'deposit': 'received',
  'applied': 'applied to bill',
  'returned': 'returned',
  'substituted': 'substituted',
  'open': 'opened',
  'end': 'ended',
  'review': 'reviewed',
  'signed': 'signed',
  'revoked': 'revoked',
  'granted': 'granted',
  'generated': 'generated',
  'reviewed': 'reviewed',
  'discharged': 'discharged',
  'accepted': 'accepted',
};

/// `"ipd.discharge_summary.finalize"` -> `"Discharge summary finalized"`.
/// Unknown actions fall back to their own words, as on the web.
String describeAction(String action) {
  final parts = action.split('.').where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '';
  final verb = _verbs[parts.last];
  final subjectKey = parts
      .sublist(0, parts.length - 1)
      .reversed
      .firstWhere(_subjects.containsKey, orElse: () => '');
  final subject = _subjects[subjectKey];
  if (subject != null && verb != null) return '$subject $verb';
  final words = (parts.length > 1 ? parts.sublist(1) : parts)
      .join(' ')
      .replaceAll('_', ' ');
  return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
}
