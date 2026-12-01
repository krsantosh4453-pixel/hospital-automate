import '../../../core/network/api_client.dart';

/// Frees an admission's bed (web IPD.jsx "Release bed"). Kept apart from
/// IpdRepository so its fake stays separate.
abstract interface class IpdBedsRepository {
  Future<void> releaseBed(int admissionId);
}

class ApiIpdBedsRepository implements IpdBedsRepository {
  ApiIpdBedsRepository(this._api);

  final ApiClient _api;

  @override
  Future<void> releaseBed(int admissionId) => _api.post(
    'ipd/admissions/$admissionId/release_bed/',
    body: const <String, Object?>{},
    decode: (_) {},
  );
}
