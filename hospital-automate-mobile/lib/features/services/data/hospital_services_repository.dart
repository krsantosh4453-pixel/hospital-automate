import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';

/// One row of a hospital-service list. Each resource has its own fields
/// (web serviceConfigs.js reads them by name), so rows stay as JSON maps.
typedef ServiceRow = Map<String, Object?>;

/// Support services (`services/<resource>/`): OT, ambulance, mortuary, CSSD,
/// laundry, leave, feedback and templates. The server enforces roles, the
/// order of steps and tenancy.
abstract interface class HospitalServicesRepository {
  Future<List<ServiceRow>> rows(String resource, int hospitalId);

  Future<void> create(String resource, ServiceRow body, int hospitalId);

  /// A status step: `POST services/<resource>/<id>/<verb>/`.
  Future<void> act(
    String resource,
    int id,
    String verb,
    ServiceRow body,
    int hospitalId,
  );
}

class ApiHospitalServicesRepository implements HospitalServicesRepository {
  ApiHospitalServicesRepository(this._api);

  final ApiClient _api;

  String _path(String resource) => 'services/$resource/';

  @override
  Future<List<ServiceRow>> rows(String resource, int hospitalId) =>
      getAllRows(_api, _path(resource), query: {'hospital': hospitalId});

  @override
  Future<void> create(String resource, ServiceRow body, int hospitalId) =>
      _api.post(
        '${_path(resource)}?hospital=$hospitalId',
        body: body,
        decode: (_) {},
      );

  @override
  Future<void> act(
    String resource,
    int id,
    String verb,
    ServiceRow body,
    int hospitalId,
  ) => _api.post(
    '${_path(resource)}$id/$verb/?hospital=$hospitalId',
    body: body,
    decode: (_) {},
  );
}
