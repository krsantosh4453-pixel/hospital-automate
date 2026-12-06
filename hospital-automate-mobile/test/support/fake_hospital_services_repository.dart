import 'package:hms_mobile/features/services/data/hospital_services_repository.dart';

// Synthetic data only. Rows by resource, and what tests sent.
class FakeHospitalServicesRepository implements HospitalServicesRepository {
  FakeHospitalServicesRepository({
    Map<String, List<ServiceRow>> rows = const {},
  }) : rowsByResource = {...rows};

  Map<String, List<ServiceRow>> rowsByResource;
  Object? writeError;
  final List<({String resource, ServiceRow body})> created = [];
  final List<({String resource, int id, String verb, ServiceRow body})>
  actions = [];

  @override
  Future<List<ServiceRow>> rows(String resource, int hospitalId) async =>
      rowsByResource[resource] ?? const [];

  @override
  Future<void> create(String resource, ServiceRow body, int hospitalId) async {
    created.add((resource: resource, body: body));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> act(
    String resource,
    int id,
    String verb,
    ServiceRow body,
    int hospitalId,
  ) async {
    actions.add((resource: resource, id: id, verb: verb, body: body));
    if (writeError != null) throw writeError!;
  }
}
