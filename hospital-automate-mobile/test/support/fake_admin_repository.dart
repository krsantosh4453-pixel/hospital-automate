import 'package:hms_mobile/features/admin/data/admin_models.dart';
import 'package:hms_mobile/features/admin/data/admin_repository.dart';

/// Administration data for widget tests. Every call is recorded in [calls];
/// set an `*Error` field to make that call fail. All data is synthetic.
class FakeAdminRepository implements AdminRepository {
  final List<String> calls = [];

  List<AuditEntry> audit = const [];
  List<MessageDelivery> deliveryList = const [];
  List<VoiceCall> voiceCallList = const [];
  List<RightsRequest> rightsList = const [];

  Object? auditError;
  Object? deliveriesError;
  Object? voiceCallsError;
  Object? rightsError;
  Object? respondError;

  /// Answers sent with [respondToRightsRequest]: id, outcome, text.
  final List<(int, RightsOutcome, String)> answers = [];

  Future<T> _answer<T>(String name, Object? error, T value) async {
    calls.add(name);
    if (error != null) throw error;
    return value;
  }

  @override
  Future<List<AuditEntry>> recentAudit(int hospitalId) =>
      _answer('recentAudit:$hospitalId', auditError, audit);

  @override
  Future<List<MessageDelivery>> deliveries(int hospitalId) =>
      _answer('deliveries:$hospitalId', deliveriesError, deliveryList);

  @override
  Future<List<VoiceCall>> voiceCalls(int hospitalId) =>
      _answer('voiceCalls:$hospitalId', voiceCallsError, voiceCallList);

  @override
  Future<List<RightsRequest>> openRightsRequests() =>
      _answer('openRightsRequests', rightsError, rightsList);

  // ---- Role restrictions (Permissions page) ------------------------------

  List<RoleRestriction> restrictionList = const [];
  Object? restrictionsError;
  Object? restrictionWriteError;
  final List<(String, String, String)> createdRestrictions = [];
  final List<(int, String)> updatedRestrictions = [];
  final List<int> removedRestrictions = [];

  @override
  Future<List<RoleRestriction>> roleRestrictions(int hospitalId) => _answer(
    'roleRestrictions:$hospitalId',
    restrictionsError,
    restrictionList,
  );

  @override
  Future<void> createRestriction(
    int hospitalId, {
    required String role,
    required String module,
    required String access,
  }) async {
    if (restrictionWriteError != null) throw restrictionWriteError!;
    createdRestrictions.add((role, module, access));
    restrictionList = [
      ...restrictionList,
      RoleRestriction(
        id: 100 + createdRestrictions.length,
        role: role,
        module: module,
        access: access,
      ),
    ];
  }

  @override
  Future<void> updateRestriction(
    int hospitalId,
    int id, {
    required String access,
  }) async {
    if (restrictionWriteError != null) throw restrictionWriteError!;
    updatedRestrictions.add((id, access));
    restrictionList = [
      for (final r in restrictionList)
        r.id == id
            ? RoleRestriction(
                id: id,
                role: r.role,
                module: r.module,
                access: access,
              )
            : r,
    ];
  }

  @override
  Future<void> removeRestriction(int hospitalId, int id) async {
    if (restrictionWriteError != null) throw restrictionWriteError!;
    removedRestrictions.add(id);
    restrictionList = [
      for (final r in restrictionList)
        if (r.id != id) r,
    ];
  }

  // ---- Emergency (break-glass) access -------------------------------------

  List<BreakGlassGrant> grantList = const [];
  Object? grantWriteError;
  final List<bool> grantQueries = [];
  final List<(int, int, String)> openedGrants = [];
  final List<int> endedGrants = [];
  final List<(int, String)> reviewedGrants = [];

  @override
  Future<List<BreakGlassGrant>> breakGlassGrants(
    int hospitalId, {
    bool pendingReview = false,
  }) async {
    grantQueries.add(pendingReview);
    return grantList;
  }

  @override
  Future<void> openBreakGlass(
    int hospitalId,
    int patientId,
    String reason,
  ) async {
    if (grantWriteError != null) throw grantWriteError!;
    openedGrants.add((hospitalId, patientId, reason));
  }

  @override
  Future<void> endBreakGlass(int id) async => endedGrants.add(id);

  @override
  Future<void> reviewBreakGlass(int id, String note) async =>
      reviewedGrants.add((id, note));

  // ---- Security page -----------------------------------------------------

  SecurityOverview? overview;
  ServerSecurity? server;
  Object? overviewError;
  Object? serverError;

  @override
  Future<SecurityOverview> securityOverview() async {
    if (overviewError != null) throw overviewError!;
    return overview!;
  }

  @override
  Future<ServerSecurity> serverSecurity() async {
    if (serverError != null) throw serverError!;
    return server!;
  }

  // ---- Audit log page ----------------------------------------------------

  AuditPage auditPage = const AuditPage(rows: [], count: 0);
  Object? auditSearchError;
  final List<(AuditFilter, int)> auditSearches = [];

  @override
  Future<AuditPage> searchAudit(
    int hospitalId,
    AuditFilter filter, {
    int page = 1,
  }) async {
    auditSearches.add((filter, page));
    if (auditSearchError != null) throw auditSearchError!;
    return auditPage;
  }

  // ---- Nurse duty roster -------------------------------------------------

  List<WardDuty> dutyList = const [];
  List<NurseOption> nurseList = const [];
  Object? dutyWriteError;
  final List<String> dutyDays = [];
  final List<(int, int, String, String)> assignedDuties = [];
  final List<(int, bool)> dutyChanges = [];

  @override
  Future<List<WardDuty>> dutyRoster(int hospitalId, String day) async {
    dutyDays.add(day);
    return dutyList;
  }

  @override
  Future<List<NurseOption>> nurses(int hospitalId) async => nurseList;

  @override
  Future<void> assignDuty(
    int hospitalId, {
    required int nurseId,
    required int wardId,
    required String shift,
    required String day,
  }) async {
    if (dutyWriteError != null) throw dutyWriteError!;
    assignedDuties.add((nurseId, wardId, shift, day));
    dutyList = [
      ...dutyList,
      WardDuty(
        id: 900 + assignedDuties.length,
        nurseName: nurseList.firstWhere((n) => n.id == nurseId).name,
        wardName: 'Ward $wardId',
        shift: shift,
        isActive: true,
      ),
    ];
  }

  @override
  Future<void> setDutyActive(int id, {required bool active}) async {
    if (dutyWriteError != null) throw dutyWriteError!;
    dutyChanges.add((id, active));
  }

  @override
  Future<void> respondToRightsRequest(
    int id,
    RightsOutcome outcome,
    String response,
  ) async {
    calls.add('respond:$id');
    if (respondError != null) throw respondError!;
    answers.add((id, outcome, response));
  }
}
