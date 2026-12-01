import 'package:flutter_test/flutter_test.dart';
import 'package:hms_mobile/features/admin/data/admin_models.dart';
import 'package:hms_mobile/features/admin/data/audit_text.dart';

/// Shapes copied from the live backend (audit, notifications and consent
/// views); every value is synthetic.
void main() {
  test('an audit row keeps who did what to which record', () {
    final entry = AuditEntry.fromJson({
      'id': 9,
      'user': 3,
      'username': 'desk.test',
      'ip_address': '10.0.0.1',
      'action': 'patients.patient.create',
      'model_name': 'patient',
      'object_id': '12',
      'details': '',
      'created_at': '2026-11-25T09:30:00Z',
    });

    expect(entry.id, 9);
    expect(entry.username, 'desk.test');
    expect(entry.userId, 3);
    expect(entry.modelName, 'patient');
    expect(entry.objectId, '12');
    // Read as local time; the same instant as the server's UTC value.
    expect(
      entry.createdAt!.isAtSameMomentAs(DateTime.utc(2026, 11, 25, 9, 30)),
      isTrue,
    );
  });

  test('a delivery attempt keeps its result and reason', () {
    final row = MessageDelivery.fromJson({
      'id': 4,
      'patient_name': 'Test Patient One',
      'event': 'appointment_reminder',
      'channel': 'sms',
      'status': 'skipped',
      'error': 'No consent',
      'attempted_at': '2026-11-25T08:00:00Z',
    });

    expect(row.patientName, 'Test Patient One');
    expect(row.channel, 'sms');
    expect(row.status, 'skipped');
    expect(row.error, 'No consent');
    expect(row.attemptedAt, isNotNull);
  });

  test('a voice call shows its reason, else the event', () {
    final withReason = VoiceCall.fromJson({
      'id': 1,
      'patient_name': 'Test Patient Two',
      'reason': 'SMS failed',
      'event': 'token_called',
      'status': 'queued',
      'created_at': '2026-11-25T08:00:00Z',
    });
    final withoutReason = VoiceCall.fromJson({
      'id': 2,
      'patient_name': 'Test Patient Two',
      'event': 'token_called',
      'status': 'failed',
      'error': 'Provider down',
    });

    expect(withReason.reason, 'SMS failed');
    expect(withoutReason.reason, 'token_called');
    expect(withoutReason.error, 'Provider down');
  });

  test('a data request keeps its kind, due date and overdue flag', () {
    final row = RightsRequest.fromJson({
      'id': 5,
      'patient_name': 'Test Patient One',
      'kind_label': 'Erasure',
      'details': 'Delete my phone number',
      'due_at': '2026-12-01T00:00:00Z',
      'overdue': true,
    });

    expect(row.kindLabel, 'Erasure');
    expect(row.details, 'Delete my phone number');
    expect(row.dueAt, isNotNull);
    expect(row.overdue, isTrue);
    expect(RightsOutcome.inProgress.wire, 'in_progress');
  });

  group('describeAction (utils/activityText.js)', () {
    test('subject and verb become a sentence', () {
      expect(describeAction('patients.patient.create'), 'Patient created');
      expect(
        describeAction('ipd.discharge_summary.finalize'),
        'Discharge summary finalized',
      );
      expect(describeAction('auth.staff_login.failed'), 'Staff sign-in failed');
    });

    test('unknown actions fall back to their words', () {
      expect(describeAction('auth.dev_login.success'), 'Dev login success');
      expect(describeAction(''), '');
    });
  });
}
