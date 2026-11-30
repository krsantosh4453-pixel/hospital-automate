import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// The directory's two statuses (web Doctors `DOCTOR_STATUSES`); any other
/// server value is shown as it is.
abstract final class DoctorStatus {
  static const available = 'Available';
  static const onLeave = 'On Leave';
  static const all = [available, onLeave];
}

/// One row of `GET doctors/` as the web directory shows it.
@immutable
class DirectoryDoctor {
  const DirectoryDoctor({
    required this.id,
    required this.name,
    this.specialization = '',
    this.registrationNumber = '',
    this.phone = '',
    this.email = '',
    this.experience = '',
    this.availability = '',
    this.status = DoctorStatus.available,
    this.loginLinked = false,
  });

  factory DirectoryDoctor.fromJson(Map<String, Object?> json) {
    final raw = readText(json['status']) ?? '';
    return DirectoryDoctor(
      id: readInt(json['id']) ?? 0,
      name: readText(json['name']) ?? '',
      specialization: readText(json['specialization']) ?? '',
      registrationNumber: readText(json['registration_number']) ?? '',
      phone: readText(json['phone']) ?? '',
      email: readText(json['email']) ?? '',
      experience: readText(json['experience']) ?? '',
      availability: readText(json['availability']) ?? '',
      status: _normalised(raw),
      loginLinked: json['user'] != null,
    );
  }

  /// "available" → "Available"; empty → Available; others kept.
  static String _normalised(String status) {
    if (status.isEmpty) return DoctorStatus.available;
    for (final known in DoctorStatus.all) {
      if (known.toLowerCase() == status.toLowerCase()) return known;
    }
    return status;
  }

  final int id;
  final String name;
  final String specialization;
  final String registrationNumber;
  final String phone;
  final String email;
  final String experience;
  final String availability;
  final String status;

  /// The doctor has a staff login (sees their own patients).
  final bool loginLinked;

  /// The display ID ("D007"; web Doctors).
  String get ref => 'D${'$id'.padLeft(3, '0')}';

  bool get isAvailable => status == DoctorStatus.available;

  @override
  String toString() => 'DirectoryDoctor($ref)';
}

/// A doctor added or changed in the directory (web Doctors form).
@immutable
class DoctorDraft {
  const DoctorDraft({
    required this.name,
    required this.specialization,
    required this.phone,
    required this.experience,
    required this.availability,
    this.registrationNumber = '',
    this.email = '',
    this.status = DoctorStatus.available,
  });

  final String name;
  final String specialization;
  final String registrationNumber;
  final String phone;
  final String email;
  final String experience;
  final String availability;
  final String status;

  Map<String, Object?> toJson(int hospitalId) => {
    'name': name.trim(),
    'specialization': specialization.trim(),
    'registration_number': registrationNumber.trim(),
    'phone': phone.trim(),
    'email': email.trim(),
    'experience': experience.trim(),
    'availability': availability.trim(),
    'status': status.isEmpty ? DoctorStatus.available : status,
    'hospital': hospitalId,
  };
}

/// `/doctors`: the acting hospital's doctors (web Doctors page).
abstract interface class DirectoryRepository {
  Future<List<DirectoryDoctor>> doctors();

  /// Adds ([id] null) or changes a doctor.
  Future<DirectoryDoctor> saveDoctor(
    DoctorDraft draft,
    int hospitalId, {
    int? id,
  });

  /// Deletes the doctor (the server also deletes their appointments).
  Future<void> deleteDoctor(int id);
}

class ApiDirectoryRepository implements DirectoryRepository {
  ApiDirectoryRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<DirectoryDoctor>> doctors() async => [
    for (final row in await getAllRows(_api, 'doctors/'))
      DirectoryDoctor.fromJson(row),
  ];

  @override
  Future<DirectoryDoctor> saveDoctor(
    DoctorDraft draft,
    int hospitalId, {
    int? id,
  }) {
    final body = draft.toJson(hospitalId);
    DirectoryDoctor decode(Object? json) =>
        DirectoryDoctor.fromJson(asMap(json));
    return id == null
        ? _api.post('doctors/', body: body, decode: decode)
        : _api.patch('doctors/$id/', body: body, decode: decode);
  }

  @override
  Future<void> deleteDoctor(int id) => _api.delete('doctors/$id/');
}
