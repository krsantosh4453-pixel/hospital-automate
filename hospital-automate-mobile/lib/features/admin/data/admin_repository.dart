import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';
import 'admin_models.dart';

/// Administration reads and answers (AdminDashboard.jsx and its cards).
/// Staff, departments and figures come from the hospital and dashboard
/// repositories. The server decides who may read each list: 403 means the
/// role may not, and the page says so.
abstract interface class AdminRepository {
  /// Latest audit trail rows for [hospitalId] (first page).
  Future<List<AuditEntry>> recentAudit(int hospitalId);

  /// Latest notification delivery attempts (first page).
  Future<List<MessageDelivery>> deliveries(int hospitalId);

  /// Voice calls queued after a failed text message (first page).
  Future<List<VoiceCall>> voiceCalls(int hospitalId);

  /// Patients' data requests still open (received or in progress).
  Future<List<RightsRequest>> openRightsRequests();

  /// Records the hospital's answer to a data request.
  Future<void> respondToRightsRequest(
    int id,
    RightsOutcome outcome,
    String response,
  );

  // Permissions.jsx: an Admin may narrow a role's module at their hospital
  // (view only / no access), never widen it. The server enforces it.

  Future<List<RoleRestriction>> roleRestrictions(int hospitalId);

  Future<void> createRestriction(
    int hospitalId, {
    required String role,
    required String module,
    required String access,
  });

  Future<void> updateRestriction(
    int hospitalId,
    int id, {
    required String access,
  });

  /// Back to the built-in access.
  Future<void> removeRestriction(int hospitalId, int id);

  // EmergencyAccess.jsx: break-glass grants. Doctors and Nurses open
  // them; Admins and Hospital Managers review them. The server enforces it.

  Future<List<BreakGlassGrant>> breakGlassGrants(
    int hospitalId, {
    bool pendingReview = false,
  });

  Future<void> openBreakGlass(int hospitalId, int patientId, String reason);

  Future<void> endBreakGlass(int id);

  Future<void> reviewBreakGlass(int id, String note);

  /// SecuritySettings.jsx: the hospital's overview (its Admin only).
  Future<SecurityOverview> securityOverview();

  /// SecuritySettings.jsx: the server configuration (platform staff only).
  Future<ServerSecurity> serverSecurity();

  /// AuditLog.jsx: one page (50 rows) of the filtered audit trail. Only the
  /// hospital's Admin may read it; others get 403.
  Future<AuditPage> searchAudit(
    int hospitalId,
    AuditFilter filter, {
    int page = 1,
  });

  // NurseDuty.jsx: the ward roster. Only the hospital's Admin or Manager
  // may change it; the server refuses the rest with its reason.

  /// Duties of [day] (YYYY-MM-DD).
  Future<List<WardDuty>> dutyRoster(int hospitalId, String day);

  Future<List<NurseOption>> nurses(int hospitalId);

  Future<void> assignDuty(
    int hospitalId, {
    required int nurseId,
    required int wardId,
    required String shift,
    required String day,
  });

  /// Cancels ([active] false) or restores a duty.
  Future<void> setDutyActive(int id, {required bool active});
}

class ApiAdminRepository implements AdminRepository {
  ApiAdminRepository(this._api);

  final ApiClient _api;

  Future<List<T>> _firstPage<T>(
    String path,
    int hospitalId,
    T Function(Map<String, Object?>) decode,
  ) => _api.get(
    path,
    query: {'hospital': hospitalId},
    decode: (json) => [for (final row in readRows(json)) decode(row)],
  );

  @override
  Future<List<AuditEntry>> recentAudit(int hospitalId) =>
      _firstPage('audit/audit-logs/', hospitalId, AuditEntry.fromJson);

  @override
  Future<List<MessageDelivery>> deliveries(int hospitalId) => _firstPage(
    'notifications/deliveries/',
    hospitalId,
    MessageDelivery.fromJson,
  );

  @override
  Future<List<VoiceCall>> voiceCalls(int hospitalId) =>
      _firstPage('notifications/voice-calls/', hospitalId, VoiceCall.fromJson);

  @override
  Future<List<RightsRequest>> openRightsRequests() => _api.get(
    'consent/rights-requests/',
    query: {'status': 'received,in_progress'},
    decode: (json) => [
      for (final row in readRows(json)) RightsRequest.fromJson(row),
    ],
  );

  @override
  Future<void> respondToRightsRequest(
    int id,
    RightsOutcome outcome,
    String response,
  ) => _api.post(
    'consent/rights-requests/$id/respond/',
    body: {'status': outcome.wire, 'response': response},
    decode: (_) {},
  );

  static const _restrictions = 'hospital/role-restrictions/';

  @override
  Future<List<RoleRestriction>> roleRestrictions(int hospitalId) =>
      _firstPage(_restrictions, hospitalId, RoleRestriction.fromJson);

  @override
  Future<void> createRestriction(
    int hospitalId, {
    required String role,
    required String module,
    required String access,
  }) => _api.post(
    '$_restrictions?hospital=$hospitalId',
    body: {'role': role, 'module': module, 'access': access},
    decode: (_) {},
  );

  @override
  Future<void> updateRestriction(
    int hospitalId,
    int id, {
    required String access,
  }) => _api.patch(
    '$_restrictions$id/?hospital=$hospitalId',
    body: {'access': access},
    decode: (_) {},
  );

  @override
  Future<void> removeRestriction(int hospitalId, int id) =>
      _api.delete('$_restrictions$id/?hospital=$hospitalId');

  @override
  Future<List<BreakGlassGrant>> breakGlassGrants(
    int hospitalId, {
    bool pendingReview = false,
  }) async => [
    for (final row in await getAllRows(
      _api,
      'audit/break-glass/',
      query: {
        'hospital': hospitalId,
        if (pendingReview) 'pending_review': 'true',
      },
    ))
      BreakGlassGrant.fromJson(row),
  ];

  @override
  Future<void> openBreakGlass(int hospitalId, int patientId, String reason) =>
      _api.post(
        'audit/break-glass/',
        body: {'hospital': hospitalId, 'patient': patientId, 'reason': reason},
        decode: (_) {},
      );

  @override
  Future<void> endBreakGlass(int id) =>
      _api.post('audit/break-glass/$id/end/', decode: (_) {});

  @override
  Future<void> reviewBreakGlass(int id, String note) => _api.post(
    'audit/break-glass/$id/review/',
    body: {'note': note},
    decode: (_) {},
  );

  @override
  Future<SecurityOverview> securityOverview() => _api.get(
    'hospital/security-overview/',
    decode: SecurityOverview.fromJson,
  );

  @override
  Future<ServerSecurity> serverSecurity() =>
      _api.get('auth/security-settings/', decode: ServerSecurity.fromJson);

  @override
  Future<AuditPage> searchAudit(
    int hospitalId,
    AuditFilter filter, {
    int page = 1,
  }) => _api.get(
    'audit/audit-logs/',
    query: {'hospital': hospitalId, 'page': page, ...filter.toQuery()},
    decode: (json) {
      final rows = readRows(json);
      final count = json is Map ? readInt(json['count']) : null;
      return AuditPage(
        rows: [for (final row in rows) AuditEntry.fromJson(row)],
        count: count ?? rows.length,
      );
    },
  );

  static const _duties = 'nurses/ward-assignments/';

  @override
  Future<List<WardDuty>> dutyRoster(int hospitalId, String day) async => [
    for (final row in await getAllRows(
      _api,
      _duties,
      query: {'hospital': hospitalId, 'shift_date': day},
    ))
      WardDuty.fromJson(row),
  ];

  @override
  Future<List<NurseOption>> nurses(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      'nurses/nurses/',
      query: {'hospital': hospitalId},
    ))
      NurseOption.fromJson(row),
  ];

  @override
  Future<void> assignDuty(
    int hospitalId, {
    required int nurseId,
    required int wardId,
    required String shift,
    required String day,
  }) => _api.post(
    _duties,
    body: {
      'hospital': hospitalId,
      'nurse': nurseId,
      'ward': wardId,
      'shift': shift,
      'shift_date': day,
    },
    decode: (_) {},
  );

  @override
  Future<void> setDutyActive(int id, {required bool active}) =>
      _api.patch('$_duties$id/', body: {'is_active': active}, decode: (_) {});
}
