import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// Web Radiology choices (G4).
const imagingModalities = [
  'X-ray',
  'Ultrasound',
  'CT',
  'MRI',
  'Mammography',
  'Fluoroscopy',
  'ECG',
  'Echo',
  'Other',
];
const imagingPriorities = ['Routine', 'Urgent', 'STAT'];

/// `ImagingStudy.status` on the server.
abstract final class ImagingStatus {
  static const ordered = 'Ordered';
  static const scheduled = 'Scheduled';
  static const performed = 'Performed';
  static const reported = 'Reported';
  static const cancelled = 'Cancelled';

  /// Still to be done by the technician.
  static const toPerform = {ordered, scheduled};
}

/// One row of `laboratory/imaging/` (ImagingStudySerializer).
@immutable
class ImagingStudy {
  const ImagingStudy({
    required this.id,
    required this.status,
    this.accession = '',
    this.patientName = '',
    this.modality = '',
    this.bodyPart = '',
    this.indication = '',
    this.priority = 'Routine',
    this.orderedAt,
    this.scheduledFor,
    this.performedAt,
    this.reportedAt,
    this.technicianNotes = '',
    this.findings = '',
    this.impression = '',
    this.reportedByName = '',
  });

  factory ImagingStudy.fromJson(Map<String, Object?> json) => ImagingStudy(
    id: readInt(json['id']) ?? 0,
    status: readText(json['status']) ?? '',
    accession: readText(json['accession_number']) ?? '',
    patientName: readText(json['patient_name']) ?? '',
    modality: readText(json['modality']) ?? '',
    bodyPart: readText(json['body_part']) ?? '',
    indication: readText(json['indication']) ?? '',
    priority: readText(json['priority']) ?? 'Routine',
    orderedAt: readDateTime(json['ordered_at']),
    scheduledFor: readDateTime(json['scheduled_for']),
    performedAt: readDateTime(json['performed_at']),
    reportedAt: readDateTime(json['reported_at']),
    technicianNotes: readText(json['technician_notes']) ?? '',
    findings: readText(json['findings']) ?? '',
    impression: readText(json['impression']) ?? '',
    reportedByName: readText(json['reported_by_name']) ?? '',
  );

  final int id;
  final String status;
  final String accession;
  final String patientName;
  final String modality;
  final String bodyPart;
  final String indication;
  final String priority;
  final DateTime? orderedAt;
  final DateTime? scheduledFor;
  final DateTime? performedAt;
  final DateTime? reportedAt;
  final String technicianNotes;
  final String findings;
  final String impression;
  final String reportedByName;

  /// "X-ray · Chest PA".
  String get examination =>
      [modality, bodyPart].where((v) => v.isNotEmpty).join(' · ');

  /// The time the web shows for the study's current stage.
  DateTime? get when => switch (status) {
    ImagingStatus.scheduled => scheduledFor,
    ImagingStatus.reported => reportedAt,
    ImagingStatus.performed => performedAt,
    _ => orderedAt,
  };
}

/// A new imaging order (web Radiology "New imaging order").
@immutable
class ImagingOrderDraft {
  const ImagingOrderDraft({
    required this.patientId,
    required this.bodyPart,
    required this.indication,
    this.visitId,
    this.modality = 'X-ray',
    this.priority = 'Routine',
  });

  final int patientId;
  final int? visitId;
  final String modality;
  final String bodyPart;
  final String indication;
  final String priority;

  Map<String, Object?> toJson() => {
    'patient': patientId,
    'visit': visitId,
    'modality': modality,
    'body_part': bodyPart.trim(),
    'indication': indication.trim(),
    'priority': priority,
  };

  @override
  String toString() => 'ImagingOrderDraft(<redacted>)';
}

/// An image attached to a study (`laboratory/imaging/:id/images/`).
@immutable
class StudyImage {
  const StudyImage({
    required this.id,
    required this.title,
    this.fileSize,
    this.uploadedAt,
  });

  factory StudyImage.fromJson(Map<String, Object?> json) => StudyImage(
    id: readInt(json['id']) ?? 0,
    title: readText(json['title']) ?? '',
    fileSize: readInt(json['file_size']),
    uploadedAt: readDateTime(json['uploaded_at']),
  );

  final int id;
  final String title;
  final int? fileSize;
  final DateTime? uploadedAt;
}

/// Radiology (G4): a doctor orders and reports, the technician schedules
/// and performs. The server enforces every rule.
abstract interface class ImagingRepository {
  Future<List<ImagingStudy>> studies(int hospitalId);
  Future<ImagingStudy> order(ImagingOrderDraft draft);
  Future<ImagingStudy> schedule(int id, DateTime when);
  Future<ImagingStudy> perform(int id, String technicianNotes);
  Future<ImagingStudy> report(int id, String findings, String impression);
  Future<ImagingStudy> cancel(int id);
  Future<List<StudyImage>> images(int id);

  /// Attaches one file (multipart `file`) while the study is open for
  /// images; the server checks type, content, size and who may upload.
  Future<StudyImage> uploadImage(int id, String fileName, Uint8List bytes);

  /// The stored file itself, through the study's audited endpoint.
  Future<StudyFile> imageFile(int id, int imageId);
}

/// What the server accepts (laboratory/imaging_files.py): PNG, JPEG, DICOM
/// or PDF, up to 50 MB.
const imageUploadExtensions = ['png', 'jpg', 'jpeg', 'dcm', 'pdf'];
const maxImageUploadBytes = 50 * 1024 * 1024;

/// Studies that still take images (web StudyImages OPEN_FOR_IMAGES).
const imageOpenStatuses = {
  ImagingStatus.ordered,
  ImagingStatus.scheduled,
  ImagingStatus.performed,
};

/// A downloaded study file and what kind it is.
@immutable
class StudyFile {
  const StudyFile({required this.bytes, this.contentType});

  final Uint8List bytes;
  final String? contentType;

  bool get isImage => (contentType ?? '').startsWith('image/') && !isDicom;
  bool get isPdf => (contentType ?? '').contains('pdf');
  bool get isDicom => (contentType ?? '').contains('dicom');
}

class ApiImagingRepository implements ImagingRepository {
  ApiImagingRepository(this._api);

  final ApiClient _api;
  static const _base = 'laboratory/imaging/';

  static ImagingStudy _study(Object? json) =>
      ImagingStudy.fromJson(asMap(json));

  @override
  Future<List<ImagingStudy>> studies(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _base,
      query: {'hospital': hospitalId},
    ))
      ImagingStudy.fromJson(row),
  ];

  @override
  Future<ImagingStudy> order(ImagingOrderDraft draft) =>
      _api.post(_base, body: draft.toJson(), decode: _study);

  @override
  Future<ImagingStudy> schedule(int id, DateTime when) => _api.post(
    '$_base$id/schedule/',
    body: {'scheduled_for': when.toUtc().toIso8601String()},
    decode: _study,
  );

  @override
  Future<ImagingStudy> perform(int id, String technicianNotes) => _api.post(
    '$_base$id/perform/',
    body: {'technician_notes': technicianNotes.trim()},
    decode: _study,
  );

  @override
  Future<ImagingStudy> report(int id, String findings, String impression) =>
      _api.post(
        '$_base$id/report/',
        body: {'findings': findings.trim(), 'impression': impression.trim()},
        decode: _study,
      );

  @override
  Future<ImagingStudy> cancel(int id) => _api.post(
    '$_base$id/cancel/',
    body: const <String, Object?>{},
    decode: _study,
  );

  @override
  Future<List<StudyImage>> images(int id) async => [
    for (final row in await getAllRows(_api, '$_base$id/images/'))
      StudyImage.fromJson(row),
  ];

  @override
  Future<StudyImage> uploadImage(int id, String fileName, Uint8List bytes) =>
      _api.post(
        '$_base$id/images/',
        body: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: fileName),
        }),
        decode: (json) => StudyImage.fromJson(asMap(json)),
      );

  @override
  Future<StudyFile> imageFile(int id, int imageId) async {
    final file = await _api.getBytes('$_base$id/images/$imageId/');
    return StudyFile(bytes: file.bytes, contentType: file.contentType);
  }
}
