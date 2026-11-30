import 'package:hms_mobile/features/bloodbank/data/blood_bank_repository.dart';

// Synthetic data only. Blood stock and requests, and what tests sent.
class FakeBloodBankRepository implements BloodBankRepository {
  FakeBloodBankRepository({
    List<BloodLot> lots = const [],
    List<BloodRequest> requests = const [],
  }) : lotRows = [...lots],
       requestRows = [...requests];

  List<BloodLot> lotRows;
  List<BloodRequest> requestRows;
  Object? writeError;
  final List<({BloodRequestDraft draft, int? id})> saved = [];
  final List<int> deleted = [];
  final List<(int, BloodAction)> actions = [];

  @override
  Future<List<BloodLot>> inventory(int hospitalId) async => lotRows;

  @override
  Future<List<BloodRequest>> requests(int hospitalId) async => requestRows;

  @override
  Future<void> saveRequest(
    BloodRequestDraft draft,
    int hospitalId, {
    int? id,
  }) async {
    saved.add((draft: draft, id: id));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> deleteRequest(int id) async {
    deleted.add(id);
    if (writeError != null) throw writeError!;
    requestRows = [
      for (final r in requestRows)
        if (r.id != id) r,
    ];
  }

  @override
  Future<void> act(int id, BloodAction action) async {
    actions.add((id, action));
    if (writeError != null) throw writeError!;
    final status = switch (action) {
      BloodAction.approve => 'Approved',
      BloodAction.issue => 'Issued',
      BloodAction.reject => 'Rejected',
    };
    requestRows = [
      for (final r in requestRows)
        r.id == id
            ? BloodRequest(
                id: r.id,
                patientId: r.patientId,
                bloodGroup: r.bloodGroup,
                component: r.component,
                units: r.units,
                status: status,
                patientName: r.patientName,
              )
            : r,
    ];
  }
}
