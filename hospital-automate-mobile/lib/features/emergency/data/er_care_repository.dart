import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../patient/data/json_read.dart';

/// The web ER order types (Emergency.jsx "Add order"), sent as written.
const erOrderTypes = [
  'Lab',
  'Imaging',
  'Medication',
  'Procedure',
  'Consultation',
];

/// The web ER medicine routes.
const erRoutes = ['IV', 'IM', 'PO', 'SC', 'PR'];

/// The web "Prescribe medicine" form.
@immutable
class ErMedicationDraft {
  const ErMedicationDraft({
    required this.name,
    required this.dose,
    required this.route,
    required this.frequency,
    this.duration = '',
    this.prescribedBy,
  });

  final String name;
  final String dose;
  final String route;
  final String frequency;
  final String duration;
  final int? prescribedBy;

  Map<String, Object?> toJson() => {
    'name': name.trim(),
    'dose': dose.trim(),
    'route': route,
    'frequency': frequency.trim(),
    'duration': duration.trim(),
    'prescribed_by': prescribedBy,
  };
}

/// One line of the ER charge slip (`charge_slip/`); prices are applied
/// when the bill is made in Billing.
typedef ErChargeLine = ({
  String kind,
  String description,
  String status,
  DateTime? date,
});

/// Orders, medicines and the charge slip of an ER visit (web Emergency.jsx
/// and ErActions.jsx).
abstract interface class ErCareRepository {
  Future<void> addOrder(
    int visitId, {
    required String orderType,
    required String description,
    int? orderedBy,
  });

  Future<void> addMedication(int visitId, ErMedicationDraft draft);

  /// Marks a prescribed medicine as received and given.
  Future<void> administer(int visitId, int medicationId);

  Future<List<ErChargeLine>> chargeSlip(int visitId);
}

class ApiErCareRepository implements ErCareRepository {
  ApiErCareRepository(this._api);

  final ApiClient _api;

  String _visit(int id) => 'emergency/emergency-visits/$id/';

  @override
  Future<void> addOrder(
    int visitId, {
    required String orderType,
    required String description,
    int? orderedBy,
  }) => _api.post(
    '${_visit(visitId)}add_order/',
    body: {
      'order_type': orderType,
      'description': description.trim(),
      'ordered_by': orderedBy,
    },
    decode: (_) {},
  );

  @override
  Future<void> addMedication(int visitId, ErMedicationDraft draft) => _api.post(
    '${_visit(visitId)}add_medication/',
    body: draft.toJson(),
    decode: (_) {},
  );

  @override
  Future<void> administer(int visitId, int medicationId) => _api.post(
    '${_visit(visitId)}administer_medication/',
    body: {'medication_id': medicationId},
    decode: (_) {},
  );

  @override
  Future<List<ErChargeLine>> chargeSlip(int visitId) => _api.get(
    '${_visit(visitId)}charge_slip/',
    decode: (json) => [
      for (final row in readRows(asMap(json)['lines']))
        (
          kind: readText(row['kind']) ?? '',
          description: readText(row['description']) ?? '',
          status: readText(row['status']) ?? '',
          date: readDateTime(row['date']),
        ),
    ],
  );
}
