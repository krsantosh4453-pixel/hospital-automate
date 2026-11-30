import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hms_mobile/core/security/session_controller.dart';
import 'package:hms_mobile/features/doctor/data/doctor_models.dart';
import 'package:hms_mobile/features/doctor/data/visit_documents.dart';
import 'package:hms_mobile/features/doctors/data/directory_repository.dart';

import '../../support/test_app.dart';

// Consultation "Certificates & referrals" (web VisitDocuments.jsx).
// Synthetic data only.

SessionState doctorSession() => SessionState(
  user: const SessionUser(id: 90, displayName: 'dr.test', firstName: 'Test'),
  hospitals: [
    HospitalContext(
      id: 1,
      name: 'Test General Hospital',
      role: 'Doctor',
      permissions: const {
        'Dashboard.View',
        'Patients.View',
        'Appointments.View',
        'Queue.View',
        'Doctors.View',
        'Laboratory.View',
        'Prescriptions.View',
      },
    ),
  ],
  activeHospitalId: 1,
);

const openVisit = Visit(
  id: 5,
  status: Visit.inConsultation,
  patientId: 2,
  patientName: 'Test Patient Two',
  doctorId: 3,
  hospitalId: 1,
  visitType: 'OPD',
);

Future<FakeVisitDocumentsRepository> openConsultation(
  WidgetTester tester, {
  FakeVisitDocumentsRepository? documents,
  Size size = phoneSize,
}) async {
  final repo = documents ?? FakeVisitDocumentsRepository();
  await pumpApp(
    tester,
    testServices(
      session: doctorSession(),
      doctor: FakeDoctorRepository(visitRows: const [openVisit]),
      directory: FakeDirectoryRepository(
        rows: const [
          DirectoryDoctor(id: 3, name: 'Dr Test Doctor'),
          DirectoryDoctor(
            id: 21,
            name: 'Dr Synthetic Rao',
            specialization: 'Cardiology',
          ),
        ],
      ),
      visitDocuments: repo,
    ),
    size: size,
    location: '/consultation/5',
  );
  return repo;
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> typeInto(WidgetTester tester, String key, String text) async {
  final field = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(EditableText),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, String key, String option) async {
  await tapVisible(tester, find.byKey(ValueKey(key)));
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a sick-leave certificate needs an end date; fitness does not', (
    tester,
  ) async {
    final repo = await openConsultation(tester);

    await tapVisible(tester, find.byKey(const ValueKey('doc-issue')));
    await tapVisible(tester, find.byKey(const ValueKey('cert-save')));
    expect(find.text('A sick-leave certificate needs an end date.'), findsOne);
    expect(repo.issued, isEmpty);

    await choose(tester, 'cert-kind', 'Fitness');
    await typeInto(tester, 'cert-diagnosis', 'Synthetic recovery');
    await tapVisible(tester, find.byKey(const ValueKey('cert-save')));

    final sent = repo.issued.single;
    expect(sent.kind, 'Fitness');
    expect(sent.patientId, 2);
    expect(sent.toJson()['end_date'], isNull);
    expect(find.text('Certificate issued.'), findsOneWidget);
    expect(find.text('Certificate: Fitness'), findsOneWidget);
  });

  testWidgets('a referral outside the hospital names the facility', (
    tester,
  ) async {
    final repo = await openConsultation(tester);

    await tapVisible(tester, find.byKey(const ValueKey('doc-refer')));
    await choose(tester, 'ref-target', 'Outside doctor or facility');
    await tapVisible(tester, find.byKey(const ValueKey('ref-save')));
    expect(find.text('Fill in every field marked *.'), findsOneWidget);

    await typeInto(tester, 'ref-external', 'Synthetic Heart Clinic');
    await typeInto(tester, 'ref-reason', 'Synthetic echo needed');
    await tapVisible(tester, find.byKey(const ValueKey('ref-save')));

    final sent = repo.referred.single;
    expect(sent.toDoctorId, isNull);
    expect(sent.toJson()['referred_to_external'], 'Synthetic Heart Clinic');
    expect(sent.visitId, 5);
    expect(find.text('Referral sent.'), findsOneWidget);
    expect(find.text('Referral to Synthetic Heart Clinic'), findsOneWidget);
  });

  testWidgets('an internal referral offers the other doctors only', (
    tester,
  ) async {
    final repo = await openConsultation(tester);

    await tapVisible(tester, find.byKey(const ValueKey('doc-refer')));
    await tapVisible(tester, find.byKey(const ValueKey('ref-doctor')));
    expect(find.text('Dr Synthetic Rao (Cardiology)'), findsWidgets);
    expect(find.textContaining('Dr Test Doctor'), findsNothing);
    await tester.tap(find.text('Dr Synthetic Rao (Cardiology)').last);
    await tester.pumpAndSettle();
    await typeInto(tester, 'ref-reason', 'Synthetic second opinion');
    await tapVisible(tester, find.byKey(const ValueKey('ref-save')));

    expect(repo.referred.single.toDoctorId, 21);
  });

  testWidgets('a referral\'s status is changed from the list', (tester) async {
    final repo = await openConsultation(
      tester,
      documents: FakeVisitDocumentsRepository(
        referralRows: const [
          Referral(id: 5, status: 'Pending', toExternal: 'Synthetic Clinic'),
        ],
      ),
    );

    await choose(tester, 'ref-status-5', 'Accepted');

    expect(repo.statusChanges.single, (5, 'Accepted'));
    expect(find.text('Referral marked accepted.'), findsOneWidget);
  });

  testWidgets('the section and its sheets lay out at the suite standards', (
    tester,
  ) async {
    for (final (size, scale) in [(phoneSize, 2.0), (smallPhoneSize, 1.0)]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await openConsultation(
        tester,
        size: size,
        documents: FakeVisitDocumentsRepository(
          referralRows: const [
            Referral(id: 5, status: 'Pending', toExternal: 'Synthetic Clinic'),
          ],
        ),
      );
      expect(tester.takeException(), isNull, reason: 'section $size ×$scale');
      await tapVisible(tester, find.byKey(const ValueKey('doc-refer')));
      expect(tester.takeException(), isNull, reason: 'refer $size ×$scale');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}
