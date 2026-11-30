import 'package:hms_mobile/features/doctor/data/visit_documents.dart';

// Synthetic data only. Certificates and referrals in tests.
class FakeVisitDocumentsRepository implements VisitDocumentsRepository {
  FakeVisitDocumentsRepository({
    this.certificateRows = const [],
    this.referralRows = const [],
  });

  List<MedicalCertificate> certificateRows;
  List<Referral> referralRows;
  Object? writeError;
  final List<CertificateDraft> issued = [];
  final List<ReferralDraft> referred = [];
  final List<(int, String)> statusChanges = [];
  List<ImmunizationDose> doseRows = const [];
  final List<DoseDraft> recorded = [];
  final List<(int, DoseDraft)> corrected = [];

  @override
  Future<List<MedicalCertificate>> certificates(int patientId) async =>
      certificateRows;

  @override
  Future<MedicalCertificate> issueCertificate(CertificateDraft draft) async {
    issued.add(draft);
    if (writeError != null) throw writeError!;
    final created = MedicalCertificate(
      id: 70 + issued.length,
      kind: draft.kind,
      startDate: draft.startDate,
      endDate: draft.endDate,
      issuedAt: DateTime(2026, 11, 30, 10),
      doctorName: 'Dr Test Doctor',
    );
    certificateRows = [created, ...certificateRows];
    return created;
  }

  @override
  Future<List<Referral>> referrals(int patientId) async => referralRows;

  @override
  Future<Referral> refer(ReferralDraft draft) async {
    referred.add(draft);
    if (writeError != null) throw writeError!;
    final created = Referral(
      id: 80 + referred.length,
      status: 'Pending',
      toExternal: draft.toExternal,
      toDoctorName: draft.toDoctorId == null ? '' : 'Dr Synthetic Rao',
      urgency: draft.urgency,
      reason: draft.reason,
      createdAt: DateTime(2026, 11, 30, 10),
    );
    referralRows = [created, ...referralRows];
    return created;
  }

  @override
  Future<Referral> setReferralStatus(int id, String status) async {
    statusChanges.add((id, status));
    if (writeError != null) throw writeError!;
    final old = referralRows.firstWhere((r) => r.id == id);
    final updated = Referral(
      id: id,
      status: status,
      toDoctorName: old.toDoctorName,
      toExternal: old.toExternal,
      urgency: old.urgency,
      reason: old.reason,
      createdAt: old.createdAt,
    );
    referralRows = [for (final r in referralRows) r.id == id ? updated : r];
    return updated;
  }

  @override
  Future<List<ImmunizationDose>> immunizations(int patientId) async => doseRows;

  @override
  Future<ImmunizationDose> recordDose(int patientId, DoseDraft draft) async {
    recorded.add(draft);
    if (writeError != null) throw writeError!;
    final dose = _dose(90 + recorded.length, draft);
    doseRows = [dose, ...doseRows];
    return dose;
  }

  @override
  Future<ImmunizationDose> correctDose(int id, DoseDraft draft) async {
    corrected.add((id, draft));
    if (writeError != null) throw writeError!;
    final dose = _dose(id, draft);
    doseRows = [for (final d in doseRows) d.id == id ? dose : d];
    return dose;
  }

  ImmunizationDose _dose(int id, DoseDraft d) => ImmunizationDose(
    id: id,
    vaccine: d.vaccine,
    doseNumber: d.doseNumber,
    administeredOn: d.administeredOn,
    route: d.route,
    site: d.site,
    batchNumber: d.batchNumber,
    nextDueOn: d.nextDueOn,
  );
}
