import 'dart:async';

import 'package:hms_mobile/features/doctor/data/doctor_models.dart';
import 'package:hms_mobile/features/patient/data/record_models.dart';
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
}
