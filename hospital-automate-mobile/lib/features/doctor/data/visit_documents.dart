import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// Certificate kinds and referral choices (web VisitDocuments).
const certificateKinds = ['Sick leave', 'Fitness', 'Other'];
const referralUrgencies = ['Routine', 'Urgent', 'Emergency'];
const referralStatuses = ['Pending', 'Accepted', 'Declined', 'Completed'];

/// A sick-leave certificate needs an end date (server rule).
const sickLeave = 'Sick leave';

/// `clinical/certificates/` (D10): signed by the doctor, never edited.
@immutable
class MedicalCertificate {
  const MedicalCertificate({
    required this.id,
    required this.kind,
    this.diagnosis = '',
    this.remarks = '',
    this.startDate,
    this.endDate,
    this.issuedAt,
    this.doctorName = '',
  });

  factory MedicalCertificate.fromJson(Map<String, Object?> json) =>
      MedicalCertificate(
        id: readInt(json['id']) ?? 0,
        kind: readText(json['kind']) ?? '',
        diagnosis: readText(json['diagnosis']) ?? '',
        remarks: readText(json['remarks']) ?? '',
        startDate: readDate(json['start_date']),
        endDate: readDate(json['end_date']),
        issuedAt: readDateTime(json['issued_at']),
        doctorName: readText(json['doctor_name']) ?? '',
      );

  final int id;
  final String kind;
  final String diagnosis;
  final String remarks;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? issuedAt;
  final String doctorName;
}

@immutable
class CertificateDraft {
  const CertificateDraft({
    required this.patientId,
    required this.kind,
    required this.startDate,
    this.endDate,
    this.diagnosis = '',
    this.remarks = '',
  });

  final int patientId;
  final String kind;
  final DateTime startDate;
  final DateTime? endDate;
  final String diagnosis;
  final String remarks;

  Map<String, Object?> toJson() => {
    'patient': patientId,
    'kind': kind,
    'diagnosis': diagnosis.trim(),
    'start_date': isoDay(startDate),
    'end_date': endDate == null ? null : isoDay(endDate!),
    'remarks': remarks.trim(),
  };

  @override
  String toString() => 'CertificateDraft(<redacted>)';
}

/// `clinical/referrals/` (D11): only its status changes afterwards.
@immutable
class Referral {
  const Referral({
    required this.id,
    required this.status,
    this.toDoctorName = '',
    this.toExternal = '',
    this.urgency = '',
    this.specialty = '',
    this.reason = '',
    this.referringDoctorName = '',
    this.createdAt,
  });

  factory Referral.fromJson(Map<String, Object?> json) => Referral(
    id: readInt(json['id']) ?? 0,
    status: readText(json['status']) ?? '',
    toDoctorName: readText(json['referred_to_doctor_name']) ?? '',
    toExternal: readText(json['referred_to_external']) ?? '',
    urgency: readText(json['urgency']) ?? '',
    specialty: readText(json['specialty']) ?? '',
    reason: readText(json['reason']) ?? '',
    referringDoctorName: readText(json['referring_doctor_name']) ?? '',
    createdAt: readDateTime(json['created_at']),
  );

  final int id;
  final String status;
  final String toDoctorName;
  final String toExternal;
  final String urgency;
  final String specialty;
  final String reason;
  final String referringDoctorName;
  final DateTime? createdAt;

  /// Who the patient is sent to.
  String get to => toDoctorName.isNotEmpty ? toDoctorName : toExternal;
}

@immutable
class ReferralDraft {
  const ReferralDraft({
    required this.patientId,
    required this.visitId,
    required this.reason,
    this.toDoctorId,
    this.toExternal = '',
    this.specialty = '',
    this.urgency = 'Routine',
  });

  final int patientId;
  final int visitId;

  /// Exactly one of [toDoctorId] and [toExternal] (server rule).
  final int? toDoctorId;
  final String toExternal;
  final String specialty;
  final String urgency;
  final String reason;

  Map<String, Object?> toJson() => {
    'patient': patientId,
    'visit': visitId,
    'referred_to_doctor': toDoctorId,
    'referred_to_external': toDoctorId == null ? toExternal.trim() : '',
    'specialty': specialty.trim(),
    'urgency': urgency,
    'reason': reason.trim(),
  };

  @override
  String toString() => 'ReferralDraft(<redacted>)';
}

/// Certificates and referrals of a patient (web consultation tab
/// "Certificates & referrals"). The server lets only doctors write.
abstract interface class VisitDocumentsRepository {
  Future<List<MedicalCertificate>> certificates(int patientId);
  Future<MedicalCertificate> issueCertificate(CertificateDraft draft);
  Future<List<Referral>> referrals(int patientId);
  Future<Referral> refer(ReferralDraft draft);
  Future<Referral> setReferralStatus(int id, String status);
}

class ApiVisitDocumentsRepository implements VisitDocumentsRepository {
  ApiVisitDocumentsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<MedicalCertificate>> certificates(int patientId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/certificates/',
      query: {'patient': patientId},
    ))
      MedicalCertificate.fromJson(row),
  ];

  @override
  Future<MedicalCertificate> issueCertificate(CertificateDraft draft) =>
      _api.post(
        'clinical/certificates/',
        body: draft.toJson(),
        decode: (json) => MedicalCertificate.fromJson(asMap(json)),
      );

  @override
  Future<List<Referral>> referrals(int patientId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/referrals/',
      query: {'patient': patientId},
    ))
      Referral.fromJson(row),
  ];

  @override
  Future<Referral> refer(ReferralDraft draft) => _api.post(
    'clinical/referrals/',
    body: draft.toJson(),
    decode: (json) => Referral.fromJson(asMap(json)),
  );

  @override
  Future<Referral> setReferralStatus(int id, String status) => _api.patch(
    'clinical/referrals/$id/',
    body: {'status': status},
    decode: (json) => Referral.fromJson(asMap(json)),
  );
}
