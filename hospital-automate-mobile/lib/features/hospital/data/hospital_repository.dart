import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../emergency/data/emergency_models.dart' show DoctorOption;
import '../../patient/data/json_read.dart';
import 'hospital_models.dart';

/// Configuration of the acting hospital: its record, departments, wards and
/// staff. Read-only in the app; the server lists only hospitals the person
/// belongs to and answers 403 for staff lists outside Admin or Manager.
abstract interface class HospitalRepository {
  Future<HospitalInfo> hospital(int id);

  /// The acting hospital's departments, or [hospitalId]'s when given (sent
  /// as `?hospital=`, which the server prefers over `X-Hospital-ID`).
  Future<List<Department>> departments({int? hospitalId});

  /// Like [departments]: the acting hospital's wards, or [hospitalId]'s.
  Future<List<Ward>> wards({int? hospitalId});
  Future<List<StaffMember>> staff({String search});

  // Users page writes (Users.jsx). Only this hospital's Admin or Hospital
  // Manager may make them; the server refuses the rest with its reason.

  /// Invites one person with a role; they set a password from the link.
  /// [hospitalId] names the hospital (else the acting one).
  Future<InviteResult> inviteStaff(StaffInvite invite, {int? hospitalId});

  Future<StaffMember> setRole(int userId, String role);

  /// [departmentId] null means "all departments".
  Future<StaffMember> setDepartment(int userId, int? departmentId);

  /// Removes or restores the person's access to this hospital.
  Future<StaffMember> setAccess(int userId, {required bool active});

  /// A new invitation link for someone who has not set a password yet.
  Future<InviteResult> resendInvite(int userId);

  // Departments page writes (Departments.jsx).

  /// Doctors of the acting hospital, for "Head of department".
  Future<List<DoctorOption>> departmentDoctors();

  /// Creates a department, or updates [id] when given.
  Future<Department> saveDepartment(
    int hospitalId,
    DepartmentDraft draft, {
    int? id,
  });

  Future<void> setDepartmentActive(int id, {required bool active});

  // Hospitals page (Hospitals.jsx): the hospitals this login belongs to.
  // Creating and deleting are for platform administrators; the server
  // refuses everyone else with its reason.

  Future<List<HospitalInfo>> hospitals();

  /// Creates a hospital, or updates [id] when given.
  Future<HospitalInfo> saveHospital(HospitalDraft draft, {int? id});

  Future<void> setHospitalActive(int id, {required bool active});

  Future<void> deleteHospital(int id);

  /// HospitalSetup.jsx: a new ward with its rooms and beds.
  Future<WardCreated> createWardWithBeds(int hospitalId, WardDraft draft);
}

class ApiHospitalRepository implements HospitalRepository {
  ApiHospitalRepository(this._api);

  final ApiClient _api;

  @override
  Future<HospitalInfo> hospital(int id) => _api.get(
    'hospital/hospitals/$id/',
    decode: (json) => HospitalInfo.fromJson(asMap(json)),
  );

  /// `?hospital=` for [hospitalId], or nothing (the acting hospital).
  static Map<String, Object?>? _hospitalQuery(int? hospitalId) =>
      hospitalId == null ? null : {'hospital': hospitalId};

  @override
  Future<List<Department>> departments({int? hospitalId}) async => [
    for (final row in await getAllRows(
      _api,
      'hospital/departments/',
      query: _hospitalQuery(hospitalId),
    ))
      Department.fromJson(row),
  ];

  @override
  Future<List<Ward>> wards({int? hospitalId}) async => [
    for (final row in await getAllRows(
      _api,
      'hospital/wards/',
      query: _hospitalQuery(hospitalId),
    ))
      Ward.fromJson(row),
  ];

  @override
  Future<List<StaffMember>> staff({String search = ''}) => _api.get(
    'users/',
    query: {if (search.trim().isNotEmpty) 'search': search.trim()},
    decode: (json) => [
      for (final row in readRows(asMap(json)['staff']))
        StaffMember.fromJson(row),
    ],
  );

  Future<StaffMember> _membership(int userId, Map<String, Object?> change) =>
      _api.patch(
        'users/$userId/membership/',
        body: change,
        decode: (json) => StaffMember.fromJson(asMap(json)),
      );

  @override
  Future<InviteResult> inviteStaff(StaffInvite invite, {int? hospitalId}) =>
      _api.post(
        hospitalId == null
            ? 'users/invite/'
            : 'users/invite/?hospital=$hospitalId',
        body: invite.toJson(),
        decode: (json) => InviteResult.fromJson(asMap(json)),
      );

  @override
  Future<StaffMember> setRole(int userId, String role) =>
      _membership(userId, {'role': role});

  @override
  Future<StaffMember> setDepartment(int userId, int? departmentId) =>
      _membership(userId, {'department': departmentId});

  @override
  Future<StaffMember> setAccess(int userId, {required bool active}) =>
      _membership(userId, {'is_active': active});

  @override
  Future<InviteResult> resendInvite(int userId) => _api.post(
    'users/$userId/invite/',
    decode: (json) => InviteResult.fromJson(asMap(json)),
  );

  @override
  Future<List<DoctorOption>> departmentDoctors() async => [
    for (final row in await getAllRows(_api, 'doctors/'))
      DoctorOption.fromJson(row),
  ];

  @override
  Future<Department> saveDepartment(
    int hospitalId,
    DepartmentDraft draft, {
    int? id,
  }) {
    Department decode(Object? json) => Department.fromJson(asMap(json));
    final body = draft.toJson(hospitalId);
    return id == null
        ? _api.post('hospital/departments/', body: body, decode: decode)
        : _api.patch('hospital/departments/$id/', body: body, decode: decode);
  }

  @override
  Future<List<HospitalInfo>> hospitals() async => [
    for (final row in await getAllRows(_api, 'hospital/hospitals/'))
      HospitalInfo.fromJson(row),
  ];

  @override
  Future<HospitalInfo> saveHospital(HospitalDraft draft, {int? id}) {
    HospitalInfo decode(Object? json) => HospitalInfo.fromJson(asMap(json));
    return id == null
        ? _api.post('hospital/hospitals/', body: draft.toJson(), decode: decode)
        : _api.patch(
            'hospital/hospitals/$id/',
            body: draft.toJson(),
            decode: decode,
          );
  }

  @override
  Future<void> setHospitalActive(int id, {required bool active}) => _api.patch(
    'hospital/hospitals/$id/',
    body: {'is_active': active},
    decode: (_) {},
  );

  @override
  Future<WardCreated> createWardWithBeds(int hospitalId, WardDraft draft) =>
      _api.post(
        'hospital/wards/with-beds/?hospital=$hospitalId',
        body: draft.toJson(hospitalId),
        decode: (json) => WardCreated.fromJson(asMap(json)),
      );

  @override
  Future<void> deleteHospital(int id) => _api.delete('hospital/hospitals/$id/');

  @override
  Future<void> setDepartmentActive(int id, {required bool active}) =>
      _api.patch(
        'hospital/departments/$id/',
        body: {'is_active': active},
        decode: (_) {},
      );
}
