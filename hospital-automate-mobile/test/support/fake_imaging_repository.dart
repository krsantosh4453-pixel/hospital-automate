import 'dart:typed_data';

import 'package:hms_mobile/features/radiology/data/imaging_repository.dart';

// Synthetic data only. Radiology studies in tests; each write moves the
// study as the server would and records the call.
class FakeImagingRepository implements ImagingRepository {
  FakeImagingRepository({List<ImagingStudy> studies = const []})
    : rows = [...studies];

  List<ImagingStudy> rows;
  List<StudyImage> imageRows = const [];
  Object? writeError;
  final List<String> calls = [];
  final List<ImagingOrderDraft> orders = [];

  ImagingStudy _move(int id, String status, String call) {
    calls.add(call);
    if (writeError != null) throw writeError!;
    final old = rows.firstWhere((s) => s.id == id);
    final moved = ImagingStudy(
      id: id,
      status: status,
      accession: old.accession,
      patientName: old.patientName,
      modality: old.modality,
      bodyPart: old.bodyPart,
      indication: old.indication,
      priority: old.priority,
    );
    rows = [for (final s in rows) s.id == id ? moved : s];
    return moved;
  }

  @override
  Future<List<ImagingStudy>> studies(int hospitalId) async => rows;

  @override
  Future<ImagingStudy> order(ImagingOrderDraft draft) async {
    orders.add(draft);
    calls.add('order');
    if (writeError != null) throw writeError!;
    final created = ImagingStudy(
      id: 100 + orders.length,
      status: ImagingStatus.ordered,
      accession: 'IMG-SYN-${orders.length}',
      patientName: 'Synthetic Patient',
      modality: draft.modality,
      bodyPart: draft.bodyPart,
      indication: draft.indication,
      priority: draft.priority,
    );
    rows = [...rows, created];
    return created;
  }

  @override
  Future<ImagingStudy> schedule(int id, DateTime when) async =>
      _move(id, ImagingStatus.scheduled, 'schedule:$id');

  @override
  Future<ImagingStudy> perform(int id, String technicianNotes) async =>
      _move(id, ImagingStatus.performed, 'perform:$id:$technicianNotes');

  @override
  Future<ImagingStudy> report(
    int id,
    String findings,
    String impression,
  ) async =>
      _move(id, ImagingStatus.reported, 'report:$id:$findings|$impression');

  @override
  Future<ImagingStudy> cancel(int id) async =>
      _move(id, ImagingStatus.cancelled, 'cancel:$id');

  @override
  Future<List<StudyImage>> images(int id) async => imageRows;

  /// Every upload as (study id, file name, size); [uploadError] fails it.
  final List<(int, String, int)> uploads = [];
  Object? uploadError;

  /// What [imageFile] returns, per image id.
  Map<int, StudyFile> files = {};

  @override
  Future<StudyImage> uploadImage(
    int id,
    String fileName,
    Uint8List bytes,
  ) async {
    if (uploadError != null) throw uploadError!;
    uploads.add((id, fileName, bytes.length));
    final image = StudyImage(
      id: 500 + uploads.length,
      title: fileName,
      fileSize: bytes.length,
      uploadedAt: DateTime(2026, 12, 1, 10),
    );
    imageRows = [...imageRows, image];
    return image;
  }

  @override
  Future<StudyFile> imageFile(int id, int imageId) async =>
      files[imageId] ?? StudyFile(bytes: Uint8List(0));
}
