import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../doctor/data/doctor_models.dart';
import '../../emergency/data/emergency_models.dart' show DoctorOption;
import '../../patient/data/appointment_models.dart';
import '../../patient/data/json_read.dart';
import '../../patient/data/record_models.dart';
import 'patient_record.dart';

/// A new patient registered at the front desk (`POST patients/`).
@immutable
class NewPatientDraft {
  const NewPatientDraft({
    required this.name,
    required this.dateOfBirth,
    required this.gender,
    required this.phone,
  });

  final String name;
  final DateTime dateOfBirth;
  final String gender;
  final String phone;

  Map<String, Object?> toJson(int hospitalId, {bool confirmNew = false}) => {
    'name': name,
    'date_of_birth': isoDay(dateOfBirth),
    'gender': gender,
    'phone': phone,
    'hospital': hospitalId,
    if (confirmNew) 'confirm_new': true,
  };

  @override
  String toString() => 'NewPatientDraft(<redacted>)';
}

/// A booking made or changed at the front desk (web Appointments form).
@immutable
class AppointmentDraft {
  const AppointmentDraft({
    required this.patientId,
    required this.doctorId,
    required this.date,
    required this.time,
    this.reason = '',
    this.village = '',
    this.contact = '',
  });

  final int patientId;
  final int doctorId;
  final DateTime date;

  /// `HH:MM`.
  final String time;
  final String reason;
  final String village;
  final String contact;

  Map<String, Object?> toJson(int hospitalId, {String? status}) => {
    'hospital': hospitalId,
    'patient': patientId,
    'doctor': doctorId,
    'appointment_date': isoDay(date),
    'appointment_time': time,
    'reason': reason.trim(),
    'village': village.trim(),
    'contact': contact.trim(),
    'status': ?status,
  };

  @override
  String toString() => 'AppointmentDraft(<redacted>)';
}

/// The front desk's writes. Reads (patient search, appointments, queue) use
/// the same API calls as the doctor's screens (`DoctorRepository`); the
/// server limits each to what the Receptionist role may see.
abstract interface class ReceptionRepository {
  /// Registers a new patient at [hospitalId]; the server issues the UHID.
  /// A 409 means a possible duplicate (flag `portal_account` when the
  /// number has a patient-app account: link that patient instead).
  Future<PatientSummary> registerPatient(
    NewPatientDraft draft,
    int hospitalId, {
    bool confirmNew = false,
  });

  /// Registers an existing patient (found by mobile number and date of
  /// birth) at the acting hospital (BUG-01). 404 when nobody matches.
  Future<PatientSummary> linkPatient(String phone, DateTime dateOfBirth);

  /// Checks the appointment in: the server makes the visit and the queue
  /// token, or returns the token it already made.
  Future<QueueToken> checkIn(int appointmentId);

  /// Calls the next waiting token at [hospitalId] (web "Call next patient").
  /// 404 when nobody waits; 409 while that patient's doctor still has one in
  /// consultation, or when another desk called the same token a moment ago.
  Future<QueueToken> callNext(int hospitalId);

  /// The acting hospital's registered doctors (the booking form's choices).
  Future<List<DoctorOption>> doctors();

  /// A minimal record for a name the desk books that matches no patient
  /// (web Appointments `resolvePatientId`: age 0, gender not specified).
  Future<PatientSummary> createBookingPatient(
    String name,
    String phone,
    int hospitalId,
  );

  /// Books ([id] null) or changes a booking; changing keeps [status].
  Future<Appointment> saveAppointment(
    AppointmentDraft draft,
    int hospitalId, {
    int? id,
    String? status,
  });

  /// Sets the booking's status to Cancelled.
  Future<Appointment> cancelAppointment(int id);

  /// Removes the booking.
  Future<void> deleteAppointment(int id);

  /// Page [page] (from 1) of the acting hospital's patients.
  Future<PatientListPage> patientPage(int page);

  /// The patient's full record (the details sheet and the edit form).
  Future<PatientRecord> patientRecord(int id);

  /// Saves the edited record (web Patients form, every field sent).
  Future<PatientRecord> updatePatient(PatientRecord record, int hospitalId);

  /// Removes a registration made in error; the server keeps it, with who
  /// removed it, when and [reason] (at least [minRemovalReason] letters).
  Future<void> removePatient(int id, String reason);
}

/// The shortest removal reason the server accepts
/// (backend/audit/entered_in_error.py `MIN_REASON_LENGTH`).
const minRemovalReason = 5;

class ApiReceptionRepository implements ReceptionRepository {
  ApiReceptionRepository(this._api);

  final ApiClient _api;

  @override
  Future<PatientSummary> registerPatient(
    NewPatientDraft draft,
    int hospitalId, {
    bool confirmNew = false,
  }) => _api.post(
    'patients/',
    body: draft.toJson(hospitalId, confirmNew: confirmNew),
    decode: (json) => PatientSummary.fromJson(asMap(json)),
  );

  @override
  Future<PatientSummary> linkPatient(String phone, DateTime dateOfBirth) =>
      _api.post(
        'patients/link/',
        body: {'phone': phone, 'date_of_birth': isoDay(dateOfBirth)},
        decode: (json) => PatientSummary.fromJson(asMap(json)),
      );

  @override
  Future<QueueToken> checkIn(int appointmentId) => _api.post(
    'encounters/queue-tokens/issue/',
    body: {'appointment': appointmentId},
    decode: (json) => QueueToken.fromJson(asMap(json)),
  );

  @override
  Future<QueueToken> callNext(int hospitalId) => _api.post(
    // The server reads the hospital from the query or the body.
    'encounters/queue-tokens/call-next/',
    body: {'hospital': hospitalId},
    decode: (json) => QueueToken.fromJson(asMap(json)),
  );

  @override
  Future<List<DoctorOption>> doctors() async => [
    for (final row in await getAllRows(_api, 'doctors/'))
      DoctorOption.fromJson(row),
  ];

  @override
  Future<PatientSummary> createBookingPatient(
    String name,
    String phone,
    int hospitalId,
  ) => _api.post(
    'patients/',
    body: {
      'name': name.trim(),
      'age': 0,
      'gender': 'Not specified',
      'phone': phone.trim(),
      'condition': 'Appointment booking',
      'status': 'Active',
      'hospital': hospitalId,
    },
    decode: (json) => PatientSummary.fromJson(asMap(json)),
  );

  @override
  Future<Appointment> saveAppointment(
    AppointmentDraft draft,
    int hospitalId, {
    int? id,
    String? status,
  }) {
    final body = draft.toJson(hospitalId, status: status);
    Appointment decode(Object? json) => Appointment.fromJson(asMap(json));
    return id == null
        ? _api.post('appointments/', body: body, decode: decode)
        : _api.patch('appointments/$id/', body: body, decode: decode);
  }

  @override
  Future<Appointment> cancelAppointment(int id) => _api.patch(
    'appointments/$id/',
    body: {'status': AppointmentStatus.cancelled},
    decode: (json) => Appointment.fromJson(asMap(json)),
  );

  @override
  Future<void> deleteAppointment(int id) => _api.delete('appointments/$id/');

  @override
  Future<PatientListPage> patientPage(int page) => _api.get(
    'patients/',
    query: {'page': page},
    decode: (json) {
      final rows = [
        for (final row in readRows(json)) PatientSummary.fromJson(row),
      ];
      return PatientListPage(
        rows: List.unmodifiable(rows),
        count: (json is Map ? readInt(json['count']) : null) ?? rows.length,
        hasNext: hasNextPage(json),
      );
    },
  );

  @override
  Future<PatientRecord> patientRecord(int id) => _api.get(
    'patients/$id/',
    decode: (json) => PatientRecord.fromJson(asMap(json)),
  );

  @override
  Future<PatientRecord> updatePatient(PatientRecord record, int hospitalId) =>
      _api.patch(
        'patients/${record.id}/',
        body: record.toJson(hospitalId),
        decode: (json) => PatientRecord.fromJson(asMap(json)),
      );

  @override
  Future<void> removePatient(int id, String reason) =>
      _api.delete('patients/$id/', body: {'reason': reason.trim()});
}
