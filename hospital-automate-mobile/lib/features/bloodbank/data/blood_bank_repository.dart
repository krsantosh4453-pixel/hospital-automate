import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// The web blood bank's choices (BloodBank.jsx).
const bloodGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
const bloodComponents = [
  'Whole Blood',
  'Packed Red Cells',
  'Platelets',
  'Fresh Frozen Plasma',
  'Cryoprecipitate',
];

/// One inventory lot (`bloodbank/inventory/`).
@immutable
class BloodLot {
  const BloodLot({
    required this.id,
    required this.bloodGroup,
    required this.component,
    required this.units,
    this.expiryDate,
  });

  factory BloodLot.fromJson(Map<String, Object?> json) => BloodLot(
    id: readInt(json['id']) ?? 0,
    bloodGroup: readText(json['blood_group']) ?? '',
    component: readText(json['component']) ?? '',
    units: readInt(json['units']) ?? 0,
    expiryDate: readDate(json['expiry_date']),
  );

  final int id;
  final String bloodGroup;
  final String component;
  final int units;
  final DateTime? expiryDate;

  /// Whole days until expiry from [today]; negative once expired.
  int? daysLeft(DateTime today) => expiryDate?.difference(today).inDays;
}

/// A request for blood for a patient (`bloodbank/requests/`):
/// Requested, then Approved (stock checked) or Rejected, then Issued.
@immutable
class BloodRequest {
  const BloodRequest({
    required this.id,
    required this.patientId,
    required this.bloodGroup,
    required this.component,
    required this.units,
    required this.status,
    this.patientName = '',
    this.createdAt,
  });

  factory BloodRequest.fromJson(Map<String, Object?> json) => BloodRequest(
    id: readInt(json['id']) ?? 0,
    patientId: readInt(json['patient']) ?? 0,
    bloodGroup: readText(json['blood_group']) ?? '',
    component: readText(json['component']) ?? '',
    units: readInt(json['units']) ?? 0,
    status: readText(json['status']) ?? '',
    patientName: readText(json['patient_name']) ?? '',
    createdAt: readDateTime(json['created_at']),
  );

  final int id;
  final int patientId;
  final String bloodGroup;
  final String component;
  final int units;
  final String status;
  final String patientName;
  final DateTime? createdAt;

  bool get isRequested => status == 'Requested';
  bool get isApproved => status == 'Approved';
  bool get isOpen => isRequested || isApproved;
}

/// The web new/edit request form.
@immutable
class BloodRequestDraft {
  const BloodRequestDraft({
    required this.patientId,
    required this.bloodGroup,
    required this.component,
    required this.units,
  });

  final int patientId;
  final String bloodGroup;
  final String component;
  final int units;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'patient': patientId,
    'blood_group': bloodGroup,
    'component': component,
    'units': units,
  };
}

/// What the request list can do to a request.
enum BloodAction { approve, issue, reject }

abstract interface class BloodBankRepository {
  Future<List<BloodLot>> inventory(int hospitalId);

  Future<List<BloodRequest>> requests(int hospitalId);

  /// Creates ([id] null) or changes a request.
  Future<void> saveRequest(BloodRequestDraft draft, int hospitalId, {int? id});

  Future<void> deleteRequest(int id);

  /// Approve checks stock; issue deducts it.
  Future<void> act(int id, BloodAction action);
}

class ApiBloodBankRepository implements BloodBankRepository {
  ApiBloodBankRepository(this._api);

  final ApiClient _api;
  static const _requests = 'bloodbank/requests/';

  @override
  Future<List<BloodLot>> inventory(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      'bloodbank/inventory/',
      query: {'hospital': hospitalId},
    ))
      BloodLot.fromJson(row),
  ];

  @override
  Future<List<BloodRequest>> requests(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _requests,
      query: {'hospital': hospitalId},
    ))
      BloodRequest.fromJson(row),
  ];

  @override
  Future<void> saveRequest(
    BloodRequestDraft draft,
    int hospitalId, {
    int? id,
  }) => id == null
      ? _api.post(_requests, body: draft.toJson(hospitalId), decode: (_) {})
      : _api.patch(
          '$_requests$id/',
          body: draft.toJson(hospitalId),
          decode: (_) {},
        );

  @override
  Future<void> deleteRequest(int id) => _api.delete('$_requests$id/');

  @override
  Future<void> act(int id, BloodAction action) => _api.post(
    '$_requests$id/${action.name}/',
    body: const <String, Object?>{},
    decode: (_) {},
  );
}
