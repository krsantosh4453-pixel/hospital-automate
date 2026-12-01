import 'package:hms_mobile/features/doctors/data/directory_repository.dart';

// Synthetic data only. The /doctors directory in tests.
class FakeDirectoryRepository implements DirectoryRepository {
  FakeDirectoryRepository({this.rows = const []});

  List<DirectoryDoctor> rows;
  Object? readError;
  Object? saveError;
  Object? deleteError;
  final List<({DoctorDraft draft, int hospital, int? id})> saved = [];
  final List<int> deleted = [];

  @override
  Future<List<DirectoryDoctor>> doctors() async {
    if (readError != null) throw readError!;
    return rows;
  }

  @override
  Future<DirectoryDoctor> saveDoctor(
    DoctorDraft draft,
    int hospitalId, {
    int? id,
  }) async {
    saved.add((draft: draft, hospital: hospitalId, id: id));
    if (saveError != null) throw saveError!;
    final doctor = DirectoryDoctor(
      id: id ?? 40,
      name: draft.name,
      specialization: draft.specialization,
      phone: draft.phone,
      experience: draft.experience,
      availability: draft.availability,
      status: draft.status,
    );
    rows = [
      for (final d in rows)
        if (d.id != doctor.id) d,
      doctor,
    ];
    return doctor;
  }

  @override
  Future<void> deleteDoctor(int id) async {
    deleted.add(id);
    if (deleteError != null) throw deleteError!;
    rows = [
      for (final d in rows)
        if (d.id != id) d,
    ];
  }
}
