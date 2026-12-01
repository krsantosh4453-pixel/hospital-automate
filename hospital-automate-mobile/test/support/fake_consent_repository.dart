import 'package:hms_mobile/features/patient/data/consent_repository.dart';

// Synthetic data only. An in-memory Consent page that records every write.
class FakeConsentRepository implements ConsentRepository {
  FakeConsentRepository({
    List<ConsentForm>? formRows,
    List<ConsentRecord>? recordRows,
    List<RecordShare>? shareRows,
    List<DirectoryHospital>? hospitalRows,
    List<FamilyGrant>? familyRows,
    Map<String, bool>? choices,
  }) : formRows = formRows ?? const [],
       recordRows = [...?recordRows],
       shareRows = [...?shareRows],
       hospitalRows = hospitalRows ?? const [],
       familyRows = [...?familyRows],
       choices = {...?choices};

  final List<ConsentForm> formRows;
  final List<ConsentRecord> recordRows;
  final List<RecordShare> shareRows;
  final List<DirectoryHospital> hospitalRows;
  final List<FamilyGrant> familyRows;
  final Map<String, bool> choices;

  final List<(String, String)> signed = [];
  final List<int> withdrawn = [];
  final List<Map<String, Object?>> shared = [];
  final List<int> stopped = [];
  final List<(int, String, String)> asked = [];
  final List<(String, bool)> choiceChanges = [];
  final List<int> removedFamily = [];
  Object? writeError;

  Future<void> _write() async {
    final error = writeError;
    if (error != null) throw error;
  }

  @override
  Future<List<ConsentForm>> forms() async => formRows;

  @override
  Future<List<ConsentRecord>> records() async => [...recordRows];

  @override
  Future<ConsentRecord> sign(String formId, String signedName) async {
    await _write();
    signed.add((formId, signedName));
    final record = ConsentRecord(
      id: 100 + signed.length,
      form: formId,
      isActive: true,
      signedName: signedName,
      signedAt: DateTime(2026, 12, 1),
    );
    recordRows.insert(0, record);
    return record;
  }

  @override
  Future<void> withdraw(int recordId) async {
    await _write();
    withdrawn.add(recordId);
    recordRows.removeWhere((r) => r.id == recordId);
  }

  @override
  Future<List<RecordShare>> shares() async => [...shareRows];

  @override
  Future<List<DirectoryHospital>> hospitals() async => hospitalRows;

  @override
  Future<RecordShare> share({
    required int recipientHospital,
    required List<String> scope,
    required String purpose,
    required DateTime expiresAt,
  }) async {
    await _write();
    shared.add({
      'recipient_hospital': recipientHospital,
      'scope': scope,
      'purpose': purpose,
      'expires_at': expiresAt,
    });
    final row = RecordShare(
      id: 200 + shared.length,
      scope: scope,
      isActive: true,
      recipientHospitalName: hospitalRows
          .firstWhere((h) => h.id == recipientHospital)
          .name,
      purpose: purpose,
      expiresAt: expiresAt,
    );
    shareRows.insert(0, row);
    return row;
  }

  @override
  Future<void> stopSharing(int shareId) async {
    await _write();
    stopped.add(shareId);
  }

  @override
  Future<PrivacyNotice> privacyNotice(int hospitalId) async =>
      const PrivacyNotice(
        responseDays: 30,
        kinds: [
          RightsKind('access', 'A summary of my data'),
          RightsKind('correction', 'Correct or complete my data'),
        ],
      );

  @override
  Future<List<RightsRequest>> rightsRequests() async => const [];

  @override
  Future<RightsRequest> askRights(
    int hospitalId,
    String kind,
    String details,
  ) async {
    await _write();
    asked.add((hospitalId, kind, details));
    return RightsRequest(
      id: 300 + asked.length,
      status: 'received',
      hospital: hospitalId,
      kindLabel: 'A summary of my data',
      dueAt: DateTime(2026, 12, 31),
    );
  }

  @override
  Future<Map<String, bool>> contactChoices(int hospitalId) async => {
    ...choices,
  };

  @override
  Future<void> setContactChoice(
    int hospitalId,
    String channel,
    bool allow,
  ) async {
    await _write();
    choiceChanges.add((channel, allow));
    choices[channel] = allow;
  }

  @override
  Future<List<FamilyGrant>> familyAccess() async => [...familyRows];

  @override
  Future<FamilyGrant> giveFamilyAccess({
    required String name,
    required String relationship,
    required String phone,
  }) async {
    await _write();
    final grant = FamilyGrant(
      id: 400 + familyRows.length,
      name: name,
      relationship: relationship,
      phone: phone,
    );
    familyRows.add(grant);
    return grant;
  }

  @override
  Future<void> removeFamilyAccess(int grantId) async {
    await _write();
    removedFamily.add(grantId);
    familyRows.removeWhere((g) => g.id == grantId);
  }
}
