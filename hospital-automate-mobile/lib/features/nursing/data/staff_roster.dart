import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// Web Nurses "Add Nurse" choices, stored as written.
const nurseDepartments = [
  'General Medicine',
  'Emergency',
  'ICU',
  'Cardiology',
  'Orthopedics',
  'Pediatrics',
  'Laboratory',
];
const nurseShifts = ['Morning', 'Evening', 'Night'];
const nurseQualifications = ['GNM', 'B.Sc Nursing', 'M.Sc Nursing'];
const rosterStatuses = ['On Duty', 'Off Duty'];

/// Which staff list a roster shows.
enum RosterKind { nurses, compounders }

/// One nurse or compounder of the hospital (`nurses/`, `compounder/`).
/// A compounder row has only a name, phone and status.
@immutable
class RosterMember {
  const RosterMember({
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.department = '',
    this.shift = '',
    this.qualification = '',
    this.joiningDate,
    this.status = '',
    this.loginLinked = false,
  });

  factory RosterMember.fromJson(Map<String, Object?> json) => RosterMember(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    phone: readText(json['phone']) ?? '',
    email: readText(json['email']) ?? '',
    department: readText(json['department']) ?? '',
    shift: readText(json['shift']) ?? '',
    qualification: readText(json['qualification']) ?? '',
    joiningDate: readDate(json['joining_date']),
    status: readText(json['status']) ?? '',
    loginLinked: json['user'] != null,
  );

  final int id;
  final String name;
  final String phone;
  final String email;
  final String department;
  final String shift;
  final String qualification;
  final DateTime? joiningDate;
  final String status;
  final bool loginLinked;

  bool get onDuty => status == rosterStatuses.first;
}

/// Web Nurses "Add Nurse" form.
@immutable
class NurseDraft {
  const NurseDraft({
    required this.name,
    this.phone = '',
    this.email = '',
    this.department = 'General Medicine',
    this.shift = 'Morning',
    this.qualification = 'GNM',
    this.joiningDate,
    this.status = 'On Duty',
  });

  final String name;
  final String phone;
  final String email;
  final String department;
  final String shift;
  final String qualification;
  final DateTime? joiningDate;
  final String status;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'name': name.trim(),
    'department': department,
    'shift': shift,
    'phone': phone.trim(),
    'email': email.trim(),
    'qualification': qualification,
    'joining_date': joiningDate == null ? null : isoDay(joiningDate!),
    'status': status,
  };

  @override
  String toString() => 'NurseDraft(<redacted>)';
}

/// The hospital's nurses and compounders (web Nurses and Compounder pages).
/// Adding a nurse is for Admins and Hospital Managers (the server checks).
abstract interface class RosterRepository {
  Future<List<RosterMember>> members(RosterKind kind);
  Future<RosterMember> addNurse(NurseDraft draft, int hospitalId);
}

class ApiRosterRepository implements RosterRepository {
  ApiRosterRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<RosterMember>> members(RosterKind kind) async => [
    for (final row in await getAllRows(
      _api,
      kind == RosterKind.nurses ? 'nurses/' : 'compounder/',
    ))
      RosterMember.fromJson(row),
  ];

  @override
  Future<RosterMember> addNurse(NurseDraft draft, int hospitalId) => _api.post(
    'nurses/',
    body: draft.toJson(hospitalId),
    decode: (json) => RosterMember.fromJson(asMap(json)),
  );
}
