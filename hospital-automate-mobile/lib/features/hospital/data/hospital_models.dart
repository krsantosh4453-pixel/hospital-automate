import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// A hospital as `HospitalSerializer` sends it. Only fields the server has
/// are kept; the counts are the server's own.
@immutable
class HospitalInfo {
  const HospitalInfo({
    required this.id,
    required this.name,
    this.code,
    this.type,
    this.isActive = true,
    this.address,
    this.city,
    this.state,
    this.phone,
    this.email,
    this.departments,
    this.doctors,
    this.nurses,
    this.grievanceOfficerName,
    this.grievanceOfficerEmail,
    this.grievanceOfficerPhone,
    this.uhidPrefix,
  });

  /// A copy with the status changed (the list's status toggle).
  HospitalInfo copyWith({bool? isActive}) => HospitalInfo(
    id: id,
    name: name,
    code: code,
    type: type,
    isActive: isActive ?? this.isActive,
    address: address,
    city: city,
    state: state,
    phone: phone,
    email: email,
    departments: departments,
    doctors: doctors,
    nurses: nurses,
    grievanceOfficerName: grievanceOfficerName,
    grievanceOfficerEmail: grievanceOfficerEmail,
    grievanceOfficerPhone: grievanceOfficerPhone,
    uhidPrefix: uhidPrefix,
  );

  factory HospitalInfo.fromJson(Map<String, Object?> json) => HospitalInfo(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    code: readText(json['code']),
    type: readText(json['type']),
    isActive: json['is_active'] != false,
    address: readText(json['address']),
    city: readText(json['city']),
    state: readText(json['state']),
    phone: readText(json['phone']),
    email: readText(json['email']),
    departments: readInt(json['departments']),
    doctors: readInt(json['doctors']),
    nurses: readInt(json['nurses']),
    grievanceOfficerName: readText(json['grievance_officer_name']),
    grievanceOfficerEmail: readText(json['grievance_officer_email']),
    grievanceOfficerPhone: readText(json['grievance_officer_phone']),
    uhidPrefix: readText(json['uhid_prefix']),
  );

  final int id;
  final String name;
  final String? code;
  final String? type;
  final bool isActive;
  final String? address;
  final String? city;
  final String? state;
  final String? phone;
  final String? email;
  final int? departments;
  final int? doctors;
  final int? nurses;
  final String? grievanceOfficerName;
  final String? grievanceOfficerEmail;
  final String? grievanceOfficerPhone;

  /// Start of the UHIDs issued here; blank uses the hospital code.
  final String? uhidPrefix;

  /// Address, city and state on one line, skipping blanks.
  String? get fullAddress {
    final parts = [address, city, state].whereType<String>().toList();
    return parts.isEmpty ? null : parts.join(', ');
  }
}

/// What the hospital form saves (HospitalsContext.jsx toPayload).
@immutable
class HospitalDraft {
  const HospitalDraft({
    required this.name,
    required this.code,
    required this.phone,
    this.uhidPrefix = '',
    this.type = 'Private',
    this.address = '',
    this.email = '',
    this.grievanceOfficerName = '',
    this.grievanceOfficerEmail = '',
    this.grievanceOfficerPhone = '',
    this.isActive = true,
    this.city,
    this.state,
  });

  /// Null leaves the saved value alone (a form without the field); a
  /// string, even an empty one, is sent, so a cleared field is cleared.
  final String? city;
  final String? state;

  final String name;
  final String code;

  /// Ten digits.
  final String phone;

  /// Upper-case letters and digits; blank uses [code].
  final String uhidPrefix;

  /// "Private" or "Government".
  final String type;
  final String address;
  final String email;
  final String grievanceOfficerName;
  final String grievanceOfficerEmail;
  final String grievanceOfficerPhone;
  final bool isActive;

  Map<String, Object?> toJson() => {
    'name': name,
    'code': code.isEmpty ? null : code,
    'uhid_prefix': uhidPrefix,
    'type': type,
    'address': address,
    'phone': phone,
    'email': email,
    'grievance_officer_name': grievanceOfficerName,
    'grievance_officer_email': grievanceOfficerEmail,
    'grievance_officer_phone': grievanceOfficerPhone,
    'is_active': isActive,
    'city': ?city,
    'state': ?state,
  };
}

@immutable
class Department {
  const Department({
    required this.id,
    required this.name,
    this.code,
    this.headName,
    this.doctors,
    this.description,
    this.isActive = true,
    this.headId,
  });

  factory Department.fromJson(Map<String, Object?> json) => Department(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    code: readText(json['code']),
    headName: readText(json['head_name']),
    doctors: readInt(json['doctors']),
    description: readText(json['description']),
    isActive: json['is_active'] != false,
    headId: readInt(json['head']),
  );

  final int id;
  final String name;
  final String? code;
  final String? headName;
  final int? doctors;
  final String? description;
  final bool isActive;

  /// The head of department's doctor id.
  final int? headId;

  Department copyWith({bool? isActive}) => Department(
    id: id,
    name: name,
    code: code,
    headName: headName,
    doctors: doctors,
    description: description,
    isActive: isActive ?? this.isActive,
    headId: headId,
  );
}

/// What the department form saves (Departments.jsx payload).
@immutable
class DepartmentDraft {
  const DepartmentDraft({
    required this.name,
    this.code = '',
    this.headId,
    this.description = '',
    this.isActive = true,
  });

  final String name;

  /// Saved upper-case, as the web does.
  final String code;
  final int? headId;
  final String description;
  final bool isActive;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'name': name,
    'code': code,
    'head': headId,
    'description': description,
    'is_active': isActive,
  };
}

@immutable
class Ward {
  const Ward({required this.id, required this.name, this.wardType});

  factory Ward.fromJson(Map<String, Object?> json) => Ward(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    wardType: readText(json['ward_type']),
  );

  final int id;
  final String name;
  final String? wardType;
}

/// One staff row of `GET users/` (users/staff_admin.py), for this hospital.
/// Contact details stay on the server; the app shows who and what role.
@immutable
class StaffMember {
  const StaffMember({
    required this.userId,
    required this.name,
    this.employeeId,
    this.role,
    this.departmentId,
    this.membershipActive = false,
    this.invitePending = false,
    this.username,
    this.email,
    this.phone,
  });

  factory StaffMember.fromJson(Map<String, Object?> json) {
    final membership = asMap(json['membership']);
    return StaffMember(
      userId: readInt(json['id']) ?? 0,
      name: readText(json['name']) ?? readText(json['username']) ?? '',
      employeeId: readText(json['employee_id']),
      role: readText(membership['role']),
      departmentId: readInt(membership['department']),
      membershipActive: membership['is_active'] == true,
      invitePending: json['invite_pending'] == true,
      username: readText(json['username']),
      email: readText(json['email']),
      phone: readText(json['phone']),
    );
  }

  final int userId;
  final String name;
  final String? employeeId;
  final String? role;
  final int? departmentId;

  /// Active at this hospital (a membership can be ended without deleting it).
  final bool membershipActive;
  final bool invitePending;
  final String? username;
  final String? email;
  final String? phone;

  /// A copy with the given fields changed; [departmentId] takes a function
  /// so it can be set to null ("all departments").
  StaffMember copyWith({
    String? role,
    int? Function()? departmentId,
    bool? membershipActive,
  }) => StaffMember(
    userId: userId,
    name: name,
    employeeId: employeeId,
    role: role ?? this.role,
    departmentId: departmentId == null ? this.departmentId : departmentId(),
    membershipActive: membershipActive ?? this.membershipActive,
    invitePending: invitePending,
    username: username,
    email: email,
    phone: phone,
  );
}

/// Roles a hospital membership can hold (web config/staffRoles.js).
const staffRoles = [
  'Admin',
  'Hospital Manager',
  'Doctor',
  'Nurse',
  'Receptionist',
  'Pharmacist',
  'Compounder',
  'Lab Staff',
  'Radiology Staff',
  'Billing Staff',
  'Inventory Staff',
  'Blood Bank Staff',
];

/// `POST users/invite/`: one person invited to the acting hospital.
@immutable
class StaffInvite {
  const StaffInvite({
    required this.name,
    required this.phone,
    required this.role,
    this.email = '',
    this.departmentId,
    this.specialization = '',
  });

  final String name;

  /// Ten digits; it receives the sign-in code.
  final String phone;
  final String role;
  final String email;
  final int? departmentId;

  /// Doctors only: shown when booking (the department name if empty).
  final String specialization;

  Map<String, Object?> toJson() => {
    'name': name,
    'phone': phone,
    'email': email,
    'role': role,
    'department': departmentId,
    'specialization': specialization,
  };
}

/// The answer to an invitation or a new link: the staff row, and the link
/// when the person still has to set a password.
@immutable
class InviteResult {
  const InviteResult({
    required this.member,
    required this.invited,
    this.inviteUrl,
    this.username,
    this.emailed = false,
  });

  factory InviteResult.fromJson(Map<String, Object?> json) => InviteResult(
    member: StaffMember.fromJson(json),
    invited: json['invited'] != false,
    inviteUrl: readText(json['invite_url']),
    username: readText(json['username']),
    emailed: json['emailed'] == true,
  );

  final StaffMember member;

  /// False when the person already had an account and was only added here.
  final bool invited;
  final String? inviteUrl;
  final String? username;
  final bool emailed;
}

/// One room of a new ward: its number and how many beds it gets
/// (numbered `<room>-1`, `<room>-2`, … by the server).
@immutable
class WardRoomDraft {
  const WardRoomDraft({required this.number, required this.beds});

  final String number;
  final int beds;
}

/// `POST hospital/wards/with-beds/`: a ward with its rooms and beds, saved
/// together (WardBedsForm.jsx).
@immutable
class WardDraft {
  const WardDraft({
    required this.name,
    required this.wardType,
    required this.rooms,
  });

  final String name;
  final String wardType;
  final List<WardRoomDraft> rooms;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'name': name,
    'ward_type': wardType,
    'rooms': [
      for (final r in rooms)
        {'room_number': r.number, 'beds': r.beds, 'bed_type': wardType},
    ],
  };
}

/// What the server made of a [WardDraft].
@immutable
class WardCreated {
  const WardCreated({
    required this.name,
    required this.roomCount,
    required this.bedCount,
  });

  factory WardCreated.fromJson(Map<String, Object?> json) => WardCreated(
    name: readText(json['name']) ?? '',
    roomCount: readInt(json['room_count']) ?? 0,
    bedCount: readInt(json['bed_count']) ?? 0,
  );

  final String name;
  final int roomCount;
  final int bedCount;
}
