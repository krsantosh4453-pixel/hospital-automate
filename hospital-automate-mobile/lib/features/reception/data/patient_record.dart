import 'package:flutter/foundation.dart';

import '../../doctor/data/doctor_models.dart';
import '../../patient/data/json_read.dart';

/// The fields the web Patients form edits, as the server names them
/// (PatientSerializer). `age` is a number on the wire; the rest are text.
abstract final class PatientField {
  static const name = 'name';
  static const age = 'age';
  static const gender = 'gender';
  static const phone = 'phone';
  static const condition = 'condition';
  static const emergencyName = 'emergency_contact_name';
  static const emergencyRelation = 'emergency_contact_relation';
  static const emergencyPhone = 'emergency_contact_phone';
  static const dateOfBirth = 'date_of_birth';
  static const maritalStatus = 'marital_status';
  static const addressLine = 'address_line';
  static const city = 'city';
  static const district = 'district';
  static const state = 'state';
  static const pincode = 'pincode';
  static const idType = 'id_type';
  static const idLast4 = 'id_last4';
  static const payerType = 'payer_type';
  static const payerName = 'payer_name';
  static const policyNumber = 'policy_number';

  static const all = [
    name,
    age,
    gender,
    phone,
    condition,
    emergencyName,
    emergencyRelation,
    emergencyPhone,
    dateOfBirth,
    maritalStatus,
    addressLine,
    city,
    district,
    state,
    pincode,
    idType,
    idLast4,
    payerType,
    payerName,
    policyNumber,
  ];
}

/// Web Patients choices (`Select` options), stored as written.
const maritalStatuses = [
  'Single',
  'Married',
  'Widowed',
  'Divorced',
  'Separated',
];
const idTypes = [
  'Aadhaar',
  'PAN',
  'Voter ID',
  'Passport',
  'Driving licence',
  'ABHA',
  'Other',
];
const payerTypes = ['Self', 'Insurance', 'Government scheme', 'Corporate'];

/// Payers that must be named (server: insurer, scheme or company).
const namedPayerTypes = {'Insurance', 'Government scheme', 'Corporate'};

/// One patient as the front desk sees and edits it (`GET patients/{id}/`).
@immutable
class PatientRecord {
  PatientRecord({required this.id, this.uhid, Map<String, String>? values})
    : values = Map.unmodifiable(values ?? const {});

  factory PatientRecord.fromJson(Map<String, Object?> json) => PatientRecord(
    id: readInt(json['id']) ?? 0,
    uhid: readText(json['uhid']),
    values: {
      for (final field in PatientField.all)
        field: json[field] == null ? '' : '${json[field]}',
    },
  );

  final int id;
  final String? uhid;

  /// Every [PatientField], '' when not recorded.
  final Map<String, String> values;

  String operator [](String field) => values[field] ?? '';

  PatientRecord copyWith(Map<String, String> changes) =>
      PatientRecord(id: id, uhid: uhid, values: {...values, ...changes});

  /// The web form's PUT body: text trimmed, phones as digits, an empty date
  /// of birth as null.
  Map<String, Object?> toJson(int hospitalId) {
    String text(String field) => this[field].trim();
    String digits(String field) => this[field].replaceAll(RegExp(r'\D'), '');
    return {
      for (final field in PatientField.all)
        field: switch (field) {
          PatientField.age => int.tryParse(text(field)),
          PatientField.phone || PatientField.emergencyPhone => digits(field),
          PatientField.dateOfBirth => text(field).isEmpty ? null : text(field),
          _ => text(field),
        },
      'hospital': hospitalId,
    };
  }

  PatientSummary get summary => PatientSummary(
    id: id,
    name: this[PatientField.name],
    uhid: uhid,
    age: int.tryParse(this[PatientField.age]),
    gender: this[PatientField.gender],
    phone: this[PatientField.phone],
  );

  @override
  String toString() => 'PatientRecord(#$id, <redacted>)';
}

/// Problems in an edited record, by field (web Patients `validateForm`;
/// the server checks the same).
enum PatientProblem {
  nameRequired,
  ageRange,
  genderRequired,
  phoneDigits,
  emergencyPhoneDigits,
  emergencyPhoneMissing,
  pincode,
  idLast4,
  idTypeMissing,
  payerNameMissing,
}

Map<String, PatientProblem> checkPatient(PatientRecord r) {
  String v(String field) => r[field].trim();
  String digits(String field) => r[field].replaceAll(RegExp(r'\D'), '');
  final problems = <String, PatientProblem>{};
  if (v(PatientField.name).isEmpty) {
    problems[PatientField.name] = PatientProblem.nameRequired;
  }
  final age = int.tryParse(v(PatientField.age));
  if (age == null || age < 0 || age > 130) {
    problems[PatientField.age] = PatientProblem.ageRange;
  }
  if (v(PatientField.gender).isEmpty) {
    problems[PatientField.gender] = PatientProblem.genderRequired;
  }
  if (digits(PatientField.phone).length < 10) {
    problems[PatientField.phone] = PatientProblem.phoneDigits;
  }
  final emergency = digits(PatientField.emergencyPhone);
  if (emergency.isNotEmpty && emergency.length < 10) {
    problems[PatientField.emergencyPhone] = PatientProblem.emergencyPhoneDigits;
  } else if (v(PatientField.emergencyName).isNotEmpty && emergency.isEmpty) {
    problems[PatientField.emergencyPhone] =
        PatientProblem.emergencyPhoneMissing;
  }
  final pin = v(PatientField.pincode);
  if (pin.isNotEmpty && !RegExp(r'^\d{6}$').hasMatch(pin)) {
    problems[PatientField.pincode] = PatientProblem.pincode;
  }
  final last4 = v(PatientField.idLast4);
  if (last4.isNotEmpty && !RegExp(r'^[A-Za-z0-9]{4}$').hasMatch(last4)) {
    problems[PatientField.idLast4] = PatientProblem.idLast4;
  }
  if (last4.isNotEmpty && v(PatientField.idType).isEmpty) {
    problems[PatientField.idType] = PatientProblem.idTypeMissing;
  }
  if (namedPayerTypes.contains(v(PatientField.payerType)) &&
      v(PatientField.payerName).isEmpty) {
    problems[PatientField.payerName] = PatientProblem.payerNameMissing;
  }
  return problems;
}

/// One page of the hospital's patients (web Patients list, server-paged).
@immutable
class PatientListPage {
  const PatientListPage({
    required this.rows,
    required this.count,
    required this.hasNext,
  });

  final List<PatientSummary> rows;
  final int count;
  final bool hasNext;
}
