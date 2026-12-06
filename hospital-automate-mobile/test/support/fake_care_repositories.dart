import 'package:hms_mobile/features/emergency/data/er_care_repository.dart';
import 'package:hms_mobile/features/ipd/data/ipd_beds_repository.dart';

// Synthetic data only. ER orders, medicines and charge slip; IPD bed release.
class FakeErCareRepository implements ErCareRepository {
  FakeErCareRepository({this.slip = const []});

  List<ErChargeLine> slip;
  Object? writeError;
  final List<({int visit, String type, String description, int? by})> orders =
      [];
  final List<({int visit, ErMedicationDraft draft})> medications = [];
  final List<({int visit, int medication})> given = [];

  @override
  Future<void> addOrder(
    int visitId, {
    required String orderType,
    required String description,
    int? orderedBy,
  }) async {
    orders.add((
      visit: visitId,
      type: orderType,
      description: description,
      by: orderedBy,
    ));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> addMedication(int visitId, ErMedicationDraft draft) async {
    medications.add((visit: visitId, draft: draft));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> administer(int visitId, int medicationId) async {
    given.add((visit: visitId, medication: medicationId));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<ErChargeLine>> chargeSlip(int visitId) async => slip;
}

class FakeIpdBedsRepository implements IpdBedsRepository {
  Object? writeError;
  final List<int> released = [];

  @override
  Future<void> releaseBed(int admissionId) async {
    released.add(admissionId);
    if (writeError != null) throw writeError!;
  }
}
