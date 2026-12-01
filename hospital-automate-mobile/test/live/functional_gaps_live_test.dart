// Live run of the workflows the other live suites do not cover: front desk,
// radiology, inventory, blood bank, reports and administration. Uses the
// app's own repositories against a throwaway `seed_demo` backend (e2e
// settings). Never point this at a server with real patients: it registers
// a patient, books, orders imaging, changes stock and permissions.
//
//   HMS_LIVE_ORIGIN=http://127.0.0.1:8191 HMS_LIVE_PASSWORD=… \
//   flutter test test/live/functional_gaps_live_test.dart
//
// Skipped unless both variables are set.
@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hms_mobile/core/config/api_config.dart';
import 'package:hms_mobile/core/network/api_client.dart';
import 'package:hms_mobile/core/network/api_exception.dart';
import 'package:hms_mobile/features/admin/data/admin_repository.dart';
import 'package:hms_mobile/features/auth/auth_models.dart';
import 'package:hms_mobile/features/auth/auth_repository.dart';
import 'package:hms_mobile/features/bloodbank/data/blood_bank_repository.dart';
import 'package:hms_mobile/features/doctor/data/doctor_repository.dart';
import 'package:hms_mobile/features/hospital/data/hospital_models.dart';
import 'package:hms_mobile/features/hospital/data/hospital_repository.dart';
import 'package:hms_mobile/features/inventory/data/inventory_repository.dart';
import 'package:hms_mobile/features/pharmacy/data/pharmacy_repository.dart';
import 'package:hms_mobile/features/radiology/data/imaging_repository.dart';
import 'package:hms_mobile/features/reception/data/reception_repository.dart';
import 'package:hms_mobile/features/reports/data/reports_repository.dart';

final _env = Platform.environment;
final _origin = _env['HMS_LIVE_ORIGIN'];
final _password = _env['HMS_LIVE_PASSWORD'];
const _device = DeviceInfo(
  deviceId: 'live-test-functional-gaps',
  platform: 'other',
  appVersion: 'live-test',
);

/// A 1×1 PNG, enough for the server's content check.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00,
  0x0C, 0x49, 0x44, 0x41, 0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
  0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Matcher _apiError(ApiErrorKind kind) =>
    throwsA(isA<ApiException>().having((e) => e.kind, 'kind', kind));

void main() {
  final skip = _origin == null || _password == null
      ? 'Set HMS_LIVE_ORIGIN and HMS_LIVE_PASSWORD to run'
      : null;
  String? token;
  int? hospitalId;
  late ApiClient api;
  final run = Random().nextInt(900000) + 100000;

  setUpAll(() {
    if (skip != null) return;
    api = ApiClient(
      config: ApiConfig(origin: _origin!),
      accessToken: () async => token,
      hospitalId: () => hospitalId,
      log: (_) {},
    );
  });

  Future<Set<String>> signIn(String username, String role) async {
    final auth = ApiAuthRepository(api);
    token = null;
    token = (await auth.staffPasswordLogin(
      username,
      _password!,
      _device,
    )).access;
    final context = (await auth.meContexts()).hospitals.single;
    expect(context.role, role);
    hospitalId = context.id;
    return context.permissions;
  }

  late int patientId;
  late int portalId;

  test('1. front desk registers a patient and finds them', () async {
    await signIn('demo.desk.main', 'Receptionist');
    final desk = ApiReceptionRepository(api);
    final name = 'Synthetic Gap $run';
    final created = await desk.registerPatient(
      NewPatientDraft(
        name: name,
        dateOfBirth: DateTime(1990, 1, 1),
        gender: 'Female',
        phone: '8$run${run % 1000}'.substring(0, 10),
      ),
      hospitalId!,
    );
    patientId = created.id;
    expect(created.uhid, isNotEmpty);

    final found = await ApiDoctorRepository(api).searchPatients(name);
    expect(found.map((p) => p.id), contains(patientId));
    expect((await desk.patientRecord(patientId)).id, patientId);
    portalId = (await ApiDoctorRepository(
      api,
    ).searchPatients('Demo Portal')).first.id;
  }, skip: skip);

  test('2. the desk books, checks in once, and the token is kept', () async {
    await signIn('demo.desk.main', 'Receptionist');
    final desk = ApiReceptionRepository(api);
    final doctors = await desk.doctors();
    expect(doctors, isNotEmpty);
    final now = DateTime.now();
    final booking = await desk.saveAppointment(
      AppointmentDraft(
        patientId: patientId,
        doctorId: doctors.first.id,
        date: DateTime(now.year, now.month, now.day),
        time: '23:${(run % 50 + 10)}',
        reason: 'Synthetic follow-up',
      ),
      hospitalId!,
    );
    final first = await desk.checkIn(booking.id);
    final again = await desk.checkIn(booking.id);
    expect(first.tokenNumber, isNotNull);
    expect(again.id, first.id, reason: 'one token per appointment');
  }, skip: skip);

  test('3. radiology: order, schedule, perform, image, report', () async {
    await signIn('demo.doctor1', 'Doctor');
    final imaging = ApiImagingRepository(api);
    var study = await imaging.order(
      ImagingOrderDraft(
        patientId: portalId,
        bodyPart: 'Chest PA $run',
        indication: 'Synthetic cough',
      ),
    );
    expect(study.status, ImagingStatus.ordered);

    await signIn('demo.lab', 'Lab Staff');
    study = await imaging.schedule(
      study.id,
      DateTime.now().add(const Duration(hours: 1)),
    );
    expect(study.status, ImagingStatus.scheduled);
    study = await imaging.perform(study.id, 'Synthetic, no issues');
    expect(study.status, ImagingStatus.performed);
    final image = await imaging.uploadImage(study.id, 'scan.png', _png);
    expect(image.fileSize, _png.length);
    final file = await imaging.imageFile(study.id, image.id);
    expect(file.bytes, _png);
    expect(file.isImage, isTrue);

    await signIn('demo.doctor1', 'Doctor');
    study = await imaging.report(study.id, 'Clear lungs', 'Normal study');
    expect(study.status, ImagingStatus.reported);
    await expectLater(
      imaging.uploadImage(study.id, 'late.png', _png),
      _apiError(ApiErrorKind.validation),
    );
  }, skip: skip);

  test('4. inventory: a supplier is saved and stock moves both ways', () async {
    await signIn('demo.inventory', 'Inventory Staff');
    final store = ApiInventoryRepository(api);
    final supplier = await store.saveSupplier(
      SupplierDraft(name: 'Synthetic Supplier $run', phone: '9000012345'),
      hospitalId!,
    );
    expect(
      (await store.suppliers(hospitalId!)).map((s) => s.id),
      contains(supplier.id),
    );

    final pharmacy = ApiPharmacyRepository(api);
    final medicine = (await pharmacy.medicines()).first;
    await store.adjustStock(
      medicineId: medicine.id,
      add: true,
      quantity: 5,
      reason: 'Synthetic count correction',
    );
    final after = (await pharmacy.medicines()).firstWhere(
      (m) => m.id == medicine.id,
    );
    expect(after.quantity, medicine.quantity + 5);
    await store.adjustStock(
      medicineId: medicine.id,
      add: false,
      quantity: 5,
      reason: 'Synthetic count correction back',
    );
    final back = (await pharmacy.medicines()).firstWhere(
      (m) => m.id == medicine.id,
    );
    expect(back.quantity, medicine.quantity);
  }, skip: skip);

  test('5. blood bank: a request is raised, then rejected', () async {
    await signIn('demo.bloodbank', 'Blood Bank Staff');
    final bank = ApiBloodBankRepository(api);
    await bank.saveRequest(
      BloodRequestDraft(
        patientId: portalId,
        bloodGroup: 'O+',
        component: 'Packed red cells',
        units: 1,
      ),
      hospitalId!,
    );
    final mine = (await bank.requests(hospitalId!)).firstWhere(
      (r) => r.patientId == portalId && r.status == 'Requested',
    );
    await bank.act(mine.id, BloodAction.reject);
    final after = (await bank.requests(hospitalId!)).firstWhere(
      (r) => r.id == mine.id,
    );
    expect(after.status, isNot('Requested'));
  }, skip: skip);

  test('6. reports: the manager reads server-counted figures', () async {
    await signIn('demo.manager', 'Hospital Manager');
    final bundle = await ApiReportsRepository(api).load(
      hospitalId!,
      ReportPeriod.month,
    );
    expect(bundle.figures, isNotNull);
    expect(bundle.figures!.patients, greaterThan(0));
  }, skip: skip);

  test('7. admin: a restriction narrows a role, then is removed', () async {
    await signIn('demo.admin', 'Admin');
    final admin = ApiAdminRepository(api);
    await admin.createRestriction(
      hospitalId!,
      role: 'Receptionist',
      module: 'Billing',
      access: 'none',
    );
    final restriction = (await admin.roleRestrictions(hospitalId!))
        .firstWhere((r) => r.role == 'Receptionist' && r.module == 'Billing');

    final narrowed = await signIn('demo.desk.main', 'Receptionist');
    expect(narrowed.contains('Billing.View'), isFalse);

    await signIn('demo.admin', 'Admin');
    await admin.removeRestriction(hospitalId!, restriction.id);
    final restored = await signIn('demo.desk.main', 'Receptionist');
    expect(restored.contains('Billing.View'), isTrue);
  }, skip: skip);

  test('8. admin: a department is created and listed', () async {
    await signIn('demo.admin', 'Admin');
    final hospital = ApiHospitalRepository(api);
    final saved = await hospital.saveDepartment(
      hospitalId!,
      DepartmentDraft(name: 'Synthetic Dept $run', code: 'S$run'),
    );
    final listed = await hospital.departments(hospitalId: hospitalId);
    expect(listed.map((d) => d.id), contains(saved.id));
  }, skip: skip);
}
