import '../../../core/network/api_client.dart';
import 'json_read.dart';

/// The records a patient may share with another hospital, in the web's order
/// (backend consent/models.py SHARE_SCOPES).
const shareScopes = [
  'visits',
  'diagnoses',
  'prescriptions',
  'lab_results',
  'discharge_summaries',
  'allergies',
];

/// The ways a hospital may contact the patient (web NotificationPreferences).
const contactChannels = ['sms', 'whatsapp', 'voice', 'email'];

/// A consent form the hospital asks patients to sign (`consent/forms/`).
class ConsentForm {
  const ConsentForm({
    required this.id,
    required this.name,
    this.version,
    this.required = false,
    this.description,
  });

  factory ConsentForm.fromJson(Map<String, Object?> json) => ConsentForm(
    id: readText(json['id']) ?? '',
    name: readText(json['name']) ?? '',
    version: readText(json['version']),
    required: json['required'] == true,
    description: readText(json['description']),
  );

  final String id;
  final String name;
  final String? version;
  final bool required;
  final String? description;
}

/// A signature on a consent form (`consent/records/`).
class ConsentRecord {
  const ConsentRecord({
    required this.id,
    required this.form,
    required this.isActive,
    this.formName,
    this.signedName,
    this.signedByProxy = false,
    this.proxyRelationship,
    this.signedAt,
  });

  factory ConsentRecord.fromJson(Map<String, Object?> json) => ConsentRecord(
    id: readInt(json['id']) ?? 0,
    form: readText(json['form']) ?? '',
    isActive: json['is_active'] == true,
    formName: readText(json['form_name']),
    signedName: readText(json['signed_name']),
    signedByProxy: json['signed_by_proxy'] == true,
    proxyRelationship: readText(json['proxy_relationship']),
    signedAt: readDateTime(json['signed_at']),
  );

  final int id;
  final String form;
  final bool isActive;
  final String? formName;
  final String? signedName;
  final bool signedByProxy;
  final String? proxyRelationship;
  final DateTime? signedAt;
}

/// Records shared with another hospital until a date (`consent/shares/`).
class RecordShare {
  const RecordShare({
    required this.id,
    required this.scope,
    required this.isActive,
    this.recipientHospitalName,
    this.purpose,
    this.expiresAt,
    this.revokedAt,
    this.accessCount = 0,
  });

  factory RecordShare.fromJson(Map<String, Object?> json) => RecordShare(
    id: readInt(json['id']) ?? 0,
    scope: [
      if (json['scope'] is List)
        for (final s in json['scope'] as List) '$s',
    ],
    isActive: json['is_active'] == true,
    recipientHospitalName: readText(json['recipient_hospital_name']),
    purpose: readText(json['purpose']),
    expiresAt: readDateTime(json['expires_at']),
    revokedAt: readDateTime(json['revoked_at']),
    accessCount: readInt(json['access_count']) ?? 0,
  );

  final int id;
  final List<String> scope;
  final bool isActive;
  final String? recipientHospitalName;
  final String? purpose;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final int accessCount;
}

/// A hospital in the public directory (`hospital/directory/`).
class DirectoryHospital {
  const DirectoryHospital({required this.id, required this.name});

  final int id;
  final String name;
}

/// What a patient may ask a hospital for (`consent/privacy-notice/`).
class RightsKind {
  const RightsKind(this.value, this.label);

  final String value;
  final String label;
}

/// The hospital's privacy notice: who answers data requests, and how fast.
class PrivacyNotice {
  const PrivacyNotice({
    required this.kinds,
    this.officerName,
    this.officerEmail,
    this.officerPhone,
    this.responseDays,
  });

  factory PrivacyNotice.fromJson(Map<String, Object?> json) {
    final officer = asMap(json['grievance_officer']);
    return PrivacyNotice(
      officerName: readText(officer['name']),
      officerEmail: readText(officer['email']),
      officerPhone: readText(officer['phone']),
      responseDays: readInt(json['response_days']),
      kinds: [
        for (final row in readRows(json['kinds']))
          RightsKind(
            readText(row['value']) ?? '',
            readText(row['label']) ?? '',
          ),
      ],
    );
  }

  final String? officerName;
  final String? officerEmail;
  final String? officerPhone;
  final int? responseDays;
  final List<RightsKind> kinds;
}

/// A data-principal request (DPDP Act) and the hospital's answer.
class RightsRequest {
  const RightsRequest({
    required this.id,
    required this.status,
    this.hospital,
    this.kindLabel,
    this.createdAt,
    this.dueAt,
    this.overdue = false,
    this.response,
  });

  factory RightsRequest.fromJson(Map<String, Object?> json) => RightsRequest(
    id: readInt(json['id']) ?? 0,
    status: readText(json['status']) ?? '',
    hospital: readInt(json['hospital']),
    kindLabel: readText(json['kind_label']),
    createdAt: readDateTime(json['created_at']),
    dueAt: readDateTime(json['due_at']),
    overdue: json['overdue'] == true,
    response: readText(json['response']),
  );

  final int id;
  final String status;
  final int? hospital;
  final String? kindLabel;
  final DateTime? createdAt;
  final DateTime? dueAt;
  final bool overdue;
  final String? response;
}

/// A family member who may view the patient's records.
class FamilyGrant {
  const FamilyGrant({
    required this.id,
    required this.name,
    this.relationship,
    this.phone,
  });

  factory FamilyGrant.fromJson(Map<String, Object?> json) => FamilyGrant(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    relationship: readText(json['relationship']),
    phone: readText(json['phone']),
  );

  final int id;
  final String name;
  final String? relationship;
  final String? phone;
}

/// The patient portal's Consent page (web PatientConsent.jsx and its cards:
/// NotificationPreferences, DataRightsCard, FamilyAccessCard). Every call is
/// the signed-in patient's own; the server scopes and checks each one.
abstract interface class ConsentRepository {
  Future<List<ConsentForm>> forms();
  Future<List<ConsentRecord>> records();
  Future<ConsentRecord> sign(String formId, String signedName);
  Future<void> withdraw(int recordId);

  Future<List<RecordShare>> shares();
  Future<List<DirectoryHospital>> hospitals();
  Future<RecordShare> share({
    required int recipientHospital,
    required List<String> scope,
    required String purpose,
    required DateTime expiresAt,
  });
  Future<void> stopSharing(int shareId);

  Future<PrivacyNotice> privacyNotice(int hospitalId);
  Future<List<RightsRequest>> rightsRequests();
  Future<RightsRequest> askRights(int hospitalId, String kind, String details);

  /// The newest answer per channel (web notificationChoices.js).
  Future<Map<String, bool>> contactChoices(int hospitalId);
  Future<void> setContactChoice(int hospitalId, String channel, bool allow);

  Future<List<FamilyGrant>> familyAccess();
  Future<FamilyGrant> giveFamilyAccess({
    required String name,
    required String relationship,
    required String phone,
  });
  Future<void> removeFamilyAccess(int grantId);
}

class ApiConsentRepository implements ConsentRepository {
  ApiConsentRepository(this._api);

  final ApiClient _api;

  static void _ignore(Object? _) {}

  @override
  Future<List<ConsentForm>> forms() => _api.get(
    'consent/forms/',
    decode: (json) => [
      for (final row in readRows(asMap(json)['forms']))
        ConsentForm.fromJson(row),
    ],
  );

  @override
  Future<List<ConsentRecord>> records() => _api.get(
    'consent/records/',
    decode: (json) => [
      for (final row in readRows(json)) ConsentRecord.fromJson(row),
    ],
  );

  @override
  Future<ConsentRecord> sign(String formId, String signedName) => _api.post(
    'consent/records/',
    body: {'form': formId, 'signed_name': signedName, 'confirm': true},
    decode: (json) => ConsentRecord.fromJson(asMap(json)),
  );

  @override
  Future<void> withdraw(int recordId) => _api.post(
    'consent/records/$recordId/revoke/',
    body: const <String, Object?>{},
    decode: _ignore,
  );

  @override
  Future<List<RecordShare>> shares() => _api.get(
    'consent/shares/',
    decode: (json) => [
      for (final row in readRows(json)) RecordShare.fromJson(row),
    ],
  );

  @override
  Future<List<DirectoryHospital>> hospitals() => _api.get(
    'hospital/directory/',
    decode: (json) => [
      for (final row in readRows(json))
        if (readInt(row['id']) != null)
          DirectoryHospital(
            id: readInt(row['id'])!,
            name: readText(row['name']) ?? '',
          ),
    ],
  );

  @override
  Future<RecordShare> share({
    required int recipientHospital,
    required List<String> scope,
    required String purpose,
    required DateTime expiresAt,
  }) => _api.post(
    'consent/shares/',
    body: {
      'recipient_hospital': recipientHospital,
      'scope': scope,
      'purpose': purpose,
      'expires_at': expiresAt.toUtc().toIso8601String(),
    },
    decode: (json) => RecordShare.fromJson(asMap(json)),
  );

  @override
  Future<void> stopSharing(int shareId) => _api.post(
    'consent/shares/$shareId/revoke/',
    body: const <String, Object?>{},
    decode: _ignore,
  );

  @override
  Future<PrivacyNotice> privacyNotice(int hospitalId) => _api.get(
    'consent/privacy-notice/',
    query: {'hospital': hospitalId},
    decode: (json) => PrivacyNotice.fromJson(asMap(json)),
  );

  @override
  Future<List<RightsRequest>> rightsRequests() => _api.get(
    'consent/rights-requests/',
    decode: (json) => [
      for (final row in readRows(json)) RightsRequest.fromJson(row),
    ],
  );

  @override
  Future<RightsRequest> askRights(
    int hospitalId,
    String kind,
    String details,
  ) => _api.post(
    'consent/rights-requests/',
    body: {'hospital': hospitalId, 'kind': kind, 'details': details},
    decode: (json) => RightsRequest.fromJson(asMap(json)),
  );

  @override
  Future<Map<String, bool>> contactChoices(int hospitalId) => _api.get(
    'notifications/consents/',
    query: {'hospital': hospitalId},
    decode: (json) => currentContactChoices(readRows(json)),
  );

  @override
  Future<void> setContactChoice(int hospitalId, String channel, bool allow) =>
      _api.post(
        allow
            ? 'notifications/consents/grant/'
            : 'notifications/consents/revoke/',
        body: {
          'hospital': hospitalId,
          'patient': null,
          'purpose': 'notifications_$channel',
        },
        decode: _ignore,
      );

  @override
  Future<List<FamilyGrant>> familyAccess() => _api.get(
    'auth/patient/family-access/',
    decode: (json) => [
      for (final row in readRows(json)) FamilyGrant.fromJson(row),
    ],
  );

  @override
  Future<FamilyGrant> giveFamilyAccess({
    required String name,
    required String relationship,
    required String phone,
  }) => _api.post(
    'auth/patient/family-access/',
    body: {'name': name, 'relationship': relationship, 'phone': phone},
    decode: (json) => FamilyGrant.fromJson(asMap(json)),
  );

  @override
  Future<void> removeFamilyAccess(int grantId) => _api.post(
    'auth/patient/family-access/$grantId/revoke/',
    body: const <String, Object?>{},
    decode: _ignore,
  );
}

/// The newest answer per `notifications_<channel>` purpose, from rows the
/// server returns newest first (web utils/notificationChoices.js).
Map<String, bool> currentContactChoices(List<Map<String, Object?>> rows) {
  final choices = <String, bool>{};
  for (final row in rows) {
    final purpose = readText(row['purpose']) ?? '';
    if (!purpose.startsWith('notifications_')) continue;
    final channel = purpose.substring('notifications_'.length);
    choices.putIfAbsent(channel, () => row['granted'] == true);
  }
  return choices;
}
