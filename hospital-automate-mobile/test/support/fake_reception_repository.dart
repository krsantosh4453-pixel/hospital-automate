import 'dart:async';

import 'package:hms_mobile/features/doctor/data/doctor_models.dart';
import 'package:hms_mobile/features/emergency/data/emergency_models.dart';
import 'package:hms_mobile/features/patient/data/appointment_models.dart';
import 'package:hms_mobile/features/patient/data/record_models.dart';
import 'package:hms_mobile/features/reception/data/patient_record.dart';
import 'package:hms_mobile/features/reception/data/reception_repository.dart';

// Synthetic data only. Shared by the front-desk screen tests.
class FakeReceptionRepository implements ReceptionRepository {
  Object? registerError;
  Object? linkError;
  Object? callNextError;
  Object? checkInError;

  /// When set, check-in and Call next wait for it (to test a running call).
  Completer<void>? gate;

  /// What Call next answers (the token the server called).
  QueueToken calledToken = const QueueToken(
    id: 31,
    tokenNumber: 4,
    status: 'Called',
  );

  final List<({NewPatientDraft draft, int hospital, bool confirmNew})>
  registered = [];
  final List<(String, DateTime)> linked = [];
  final List<int> checkedIn = [];
  final List<int> calledNext = [];

  // Appointments (web Appointments page).
  List<DoctorOption> doctorRows = const [];
  Object? doctorsError;
  Object? saveError;
  Object? cancelError;
  Object? deleteError;
  final List<(String, String, int)> createdPatients = [];
  final List<({AppointmentDraft draft, int? id, String? status})> saved = [];
  final List<int> cancelled = [];
  final List<int> deleted = [];

  // Patients (web Patients page).
  Map<int, PatientListPage> pages = const {};
  Map<int, PatientRecord> records = const {};
  Object? updateError;
  Object? removeError;
  final List<int> pagesAsked = [];
  final List<PatientRecord> updated = [];
  final List<(int, String)> removed = [];

  @override
  Future<PatientSummary> registerPatient(
    NewPatientDraft draft,
    int hospitalId, {
    bool confirmNew = false,
  }) async {
    registered.add((
      draft: draft,
      hospital: hospitalId,
      confirmNew: confirmNew,
    ));
    final error = registerError;
    if (error != null) {
      registerError = null; // the second try (register anyway) succeeds
      throw error;
    }
    return PatientSummary(id: 50, name: draft.name, uhid: 'TGH-2026-000050');
  }

  @override
  Future<PatientSummary> linkPatient(String phone, DateTime dateOfBirth) async {
    linked.add((phone, dateOfBirth));
    if (linkError != null) throw linkError!;
    return const PatientSummary(
      id: 51,
      name: 'Synthetic Portal Patient',
      uhid: 'TGH-2026-000051',
    );
  }

  @override
  Future<QueueToken> checkIn(int appointmentId) async {
    checkedIn.add(appointmentId);
    await gate?.future;
    if (checkInError != null) throw checkInError!;
    return const QueueToken(id: 9, tokenNumber: 12, status: 'Waiting');
  }

  @override
  Future<QueueToken> callNext(int hospitalId) async {
    calledNext.add(hospitalId);
    await gate?.future;
    if (callNextError != null) throw callNextError!;
    return calledToken;
  }

  @override
  Future<List<DoctorOption>> doctors() async {
    if (doctorsError != null) throw doctorsError!;
    return doctorRows;
  }

  @override
  Future<PatientSummary> createBookingPatient(
    String name,
    String phone,
    int hospitalId,
  ) async {
    createdPatients.add((name, phone, hospitalId));
    return PatientSummary(id: 60, name: name, phone: phone);
  }

  @override
  Future<Appointment> saveAppointment(
    AppointmentDraft draft,
    int hospitalId, {
    int? id,
    String? status,
  }) async {
    saved.add((draft: draft, id: id, status: status));
    await gate?.future;
    if (saveError != null) throw saveError!;
    return Appointment(
      id: id ?? 90,
      status: status ?? AppointmentStatus.scheduled,
      patientId: draft.patientId,
      doctorId: draft.doctorId,
      date: draft.date,
      time: draft.time,
      reason: draft.reason,
      contact: draft.contact,
      village: draft.village,
    );
  }

  @override
  Future<Appointment> cancelAppointment(int id) async {
    cancelled.add(id);
    if (cancelError != null) throw cancelError!;
    return Appointment(id: id, status: AppointmentStatus.cancelled);
  }

  @override
  Future<void> deleteAppointment(int id) async {
    deleted.add(id);
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<PatientListPage> patientPage(int page) async {
    pagesAsked.add(page);
    return pages[page] ??
        const PatientListPage(rows: [], count: 0, hasNext: false);
  }

  @override
  Future<PatientRecord> patientRecord(int id) async => records[id]!;

  @override
  Future<PatientRecord> updatePatient(
    PatientRecord record,
    int hospitalId,
  ) async {
    updated.add(record);
    if (updateError != null) throw updateError!;
    return record;
  }

  @override
  Future<void> removePatient(int id, String reason) async {
    removed.add((id, reason));
    if (removeError != null) throw removeError!;
  }
}
