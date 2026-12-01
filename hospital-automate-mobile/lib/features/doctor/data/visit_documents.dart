import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// Certificate kinds and referral choices (web VisitDocuments).
const certificateKinds = ['Sick leave', 'Fitness', 'Other'];
const referralUrgencies = ['Routine', 'Urgent', 'Emergency'];
const referralStatuses = ['Pending', 'Accepted', 'Declined', 'Completed'];

/// A sick-leave certificate needs an end date (server rule).
const sickLeave = 'Sick leave';

/// The letterhead and patient line a printed certificate or referral shows
/// (web ClinicalDocuments.jsx): the server sends them with each record.
@immutable
class PrintedParty {
  const PrintedParty({
    this.hospitalName = '',
    this.hospitalAddress = '',
    this.patientName = '',
    this.patientAge,
    this.patientGender = '',
  });

  factory PrintedParty.fromJson(Map<String, Object?> json) => PrintedParty(
    hospitalName: readText(json['hospital_name']) ?? '',
    hospitalAddress: readText(json['hospital_address']) ?? '',
    patientName: readText(json['patient_name']) ?? '',
    patientAge: readInt(json['patient_age']),
    patientGender: readText(json['patient_gender']) ?? '',
  );

  final String hospitalName;
  final String hospitalAddress;
  final String patientName;
  final int? patientAge;
  final String patientGender;

  /// "Name, 30 y, Female" (web patientLine).
  String get patientLine => [
    if (patientName.isNotEmpty) patientName,
    if (patientAge != null) '$patientAge y',
    if (patientGender.isNotEmpty) patientGender,
  ].join(', ');
}

/// `clinical/certificates/` (D10): signed by the doctor, never edited.
@immutable
class MedicalCertificate {
  const MedicalCertificate({
    required this.id,
    required this.kind,
    this.diagnosis = '',
    this.remarks = '',
    this.startDate,
    this.endDate,
    this.issuedAt,
    this.doctorName = '',
    this.doctorSpecialization = '',
    this.party = const PrintedParty(),
  });

  factory MedicalCertificate.fromJson(Map<String, Object?> json) =>
      MedicalCertificate(
        id: readInt(json['id']) ?? 0,
        kind: readText(json['kind']) ?? '',
        diagnosis: readText(json['diagnosis']) ?? '',
        remarks: readText(json['remarks']) ?? '',
        startDate: readDate(json['start_date']),
        endDate: readDate(json['end_date']),
        issuedAt: readDateTime(json['issued_at']),
        doctorName: readText(json['doctor_name']) ?? '',
        doctorSpecialization: readText(json['doctor_specialization']) ?? '',
        party: PrintedParty.fromJson(json),
      );

  final int id;
  final String kind;
  final String diagnosis;
  final String remarks;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? issuedAt;
  final String doctorName;
  final String doctorSpecialization;
  final PrintedParty party;
}

@immutable
class CertificateDraft {
  const CertificateDraft({
    required this.patientId,
    required this.kind,
    required this.startDate,
    this.endDate,
    this.diagnosis = '',
    this.remarks = '',
  });

  final int patientId;
  final String kind;
  final DateTime startDate;
  final DateTime? endDate;
  final String diagnosis;
  final String remarks;

  Map<String, Object?> toJson() => {
    'patient': patientId,
    'kind': kind,
    'diagnosis': diagnosis.trim(),
    'start_date': isoDay(startDate),
    'end_date': endDate == null ? null : isoDay(endDate!),
    'remarks': remarks.trim(),
  };

  @override
  String toString() => 'CertificateDraft(<redacted>)';
}

/// `clinical/referrals/` (D11): only its status changes afterwards.
@immutable
class Referral {
  const Referral({
    required this.id,
    required this.status,
    this.toDoctorName = '',
    this.toExternal = '',
    this.urgency = '',
    this.specialty = '',
    this.reason = '',
    this.referringDoctorName = '',
    this.createdAt,
    this.party = const PrintedParty(),
  });

  factory Referral.fromJson(Map<String, Object?> json) => Referral(
    id: readInt(json['id']) ?? 0,
    status: readText(json['status']) ?? '',
    toDoctorName: readText(json['referred_to_doctor_name']) ?? '',
    toExternal: readText(json['referred_to_external']) ?? '',
    urgency: readText(json['urgency']) ?? '',
    specialty: readText(json['specialty']) ?? '',
    reason: readText(json['reason']) ?? '',
    referringDoctorName: readText(json['referring_doctor_name']) ?? '',
    createdAt: readDateTime(json['created_at']),
    party: PrintedParty.fromJson(json),
  );

  final int id;
  final String status;
  final String toDoctorName;
  final String toExternal;
  final String urgency;
  final String specialty;
  final String reason;
  final String referringDoctorName;
  final DateTime? createdAt;
  final PrintedParty party;

  /// Who the patient is sent to.
  String get to => toDoctorName.isNotEmpty ? toDoctorName : toExternal;
}

@immutable
class ReferralDraft {
  const ReferralDraft({
    required this.patientId,
    required this.visitId,
    required this.reason,
    this.toDoctorId,
    this.toExternal = '',
    this.specialty = '',
    this.urgency = 'Routine',
  });

  final int patientId;
  final int visitId;

  /// Exactly one of [toDoctorId] and [toExternal] (server rule).
  final int? toDoctorId;
  final String toExternal;
  final String specialty;
  final String urgency;
  final String reason;

  Map<String, Object?> toJson() => {
    'patient': patientId,
    'visit': visitId,
    'referred_to_doctor': toDoctorId,
    'referred_to_external': toDoctorId == null ? toExternal.trim() : '',
    'specialty': specialty.trim(),
    'urgency': urgency,
    'reason': reason.trim(),
  };

  @override
  String toString() => 'ReferralDraft(<redacted>)';
}

/// Vaccination routes (web VisitImmunizations `ROUTES`): stored code.
const vaccineRoutes = ['IM', 'SC', 'ID', 'Oral', 'Nasal'];

/// `clinical/immunizations/` (D15): one dose; corrected, never deleted.
@immutable
class ImmunizationDose {
  const ImmunizationDose({
    required this.id,
    required this.vaccine,
    this.doseNumber = 1,
    this.administeredOn,
    this.batchNumber = '',
    this.manufacturer = '',
    this.route = '',
    this.site = '',
    this.nextDueOn,
    this.notes = '',
  });

  factory ImmunizationDose.fromJson(Map<String, Object?> json) =>
      ImmunizationDose(
        id: readInt(json['id']) ?? 0,
        vaccine: readText(json['vaccine']) ?? '',
        doseNumber: readInt(json['dose_number']) ?? 1,
        administeredOn: readDate(json['administered_on']),
        batchNumber: readText(json['batch_number']) ?? '',
        manufacturer: readText(json['manufacturer']) ?? '',
        route: readText(json['route']) ?? '',
        site: readText(json['site']) ?? '',
        nextDueOn: readDate(json['next_due_on']),
        notes: readText(json['notes']) ?? '',
      );

  final int id;
  final String vaccine;
  final int doseNumber;
  final DateTime? administeredOn;
  final String batchNumber;
  final String manufacturer;
  final String route;
  final String site;
  final DateTime? nextDueOn;
  final String notes;

  /// Web `dueStatus`: "Overdue" before [today], "Due" otherwise, null when
  /// no next dose is planned.
  String? dueStatus(DateTime today) => nextDueOn == null
      ? null
      : nextDueOn!.isBefore(today)
      ? 'Overdue'
      : 'Due';
}

@immutable
class DoseDraft {
  const DoseDraft({
    required this.vaccine,
    required this.doseNumber,
    required this.administeredOn,
    this.batchNumber = '',
    this.manufacturer = '',
    this.route = '',
    this.site = '',
    this.nextDueOn,
    this.notes = '',
  });

  final String vaccine;
  final int doseNumber;
  final DateTime administeredOn;
  final String batchNumber;
  final String manufacturer;
  final String route;
  final String site;
  final DateTime? nextDueOn;
  final String notes;

  /// Web `payloadFromForm`; [patientId] only when recording a new dose.
  Map<String, Object?> toJson({int? patientId}) => {
    'patient': ?patientId,
    'vaccine': vaccine.trim(),
    'dose_number': doseNumber,
    'administered_on': isoDay(administeredOn),
    'batch_number': batchNumber.trim(),
    'manufacturer': manufacturer.trim(),
    'route': route,
    'site': site.trim(),
    'next_due_on': nextDueOn == null ? null : isoDay(nextDueOn!),
    'notes': notes.trim(),
  };

  @override
  String toString() => 'DoseDraft(<redacted>)';
}

/// Service order statuses (web Consultation `ORDER_STATUSES`).
const serviceOrderStatuses = ['Pending', 'Completed', 'Cancelled'];

/// `clinical/service-orders/`: a service ordered on a visit.
@immutable
class ServiceOrder {
  const ServiceOrder({
    required this.id,
    required this.serviceName,
    this.quantity = 1,
    this.status = 'Pending',
    this.remarks = '',
  });

  factory ServiceOrder.fromJson(Map<String, Object?> json) => ServiceOrder(
    id: readInt(json['id']) ?? 0,
    serviceName: readText(json['service_name']) ?? '',
    quantity: readInt(json['quantity']) ?? 1,
    status: readText(json['status']) ?? 'Pending',
    remarks: readText(json['remarks']) ?? '',
  );

  final int id;
  final String serviceName;
  final int quantity;
  final String status;
  final String remarks;
}

@immutable
class ServiceOrderDraft {
  const ServiceOrderDraft({
    required this.visitId,
    required this.serviceName,
    this.quantity = 1,
    this.status = 'Pending',
    this.remarks = '',
  });

  final int visitId;
  final String serviceName;
  final int quantity;
  final String status;
  final String remarks;

  Map<String, Object?> toJson() => {
    'visit': visitId,
    'service_name': serviceName.trim(),
    'quantity': quantity,
    'status': status.isEmpty ? 'Pending' : status,
    'remarks': remarks.trim(),
  };
}

/// One orderable service from the hospital's price list (MF-007).
typedef CatalogueService = ({String name, String category});

/// One medicine name the hospital keeps (MF-007 `pharmacy/formulary/`):
/// no prices, batches or counts, only whether any is in stock.
typedef FormularyMedicine = ({String name, String genericName, bool inStock});

/// Certificates, referrals, vaccinations and service orders (web consultation
/// tabs "Certificates & referrals", "Vaccinations" and "Service orders").
abstract interface class VisitDocumentsRepository {
  Future<List<MedicalCertificate>> certificates(int patientId);
  Future<MedicalCertificate> issueCertificate(CertificateDraft draft);
  Future<List<Referral>> referrals(int patientId);
  Future<Referral> refer(ReferralDraft draft);
  Future<Referral> setReferralStatus(int id, String status);

  /// The patient's vaccination register (doctors and nurses write).
  Future<List<ImmunizationDose>> immunizations(int patientId);
  Future<ImmunizationDose> recordDose(int patientId, DoseDraft draft);

  /// Corrects a recorded dose (audited on the server).
  Future<ImmunizationDose> correctDose(int id, DoseDraft draft);

  /// The visit's service orders (web consultation tab "Service orders").
  Future<List<ServiceOrder>> serviceOrders(int visitId);

  /// Adds ([id] null) or changes a service order.
  Future<ServiceOrder> saveServiceOrder(ServiceOrderDraft draft, {int? id});

  /// Removes an order entered in error; the server keeps it with [reason].
  Future<void> removeServiceOrder(int id, String reason);

  /// Services the hospital prices, offered as names while typing.
  Future<List<CatalogueService>> serviceCatalogue(int hospitalId);

  /// Medicine names the hospital keeps, offered while writing a prescription.
  Future<List<FormularyMedicine>> formulary(int hospitalId);
}

class ApiVisitDocumentsRepository implements VisitDocumentsRepository {
  ApiVisitDocumentsRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<MedicalCertificate>> certificates(int patientId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/certificates/',
      query: {'patient': patientId},
    ))
      MedicalCertificate.fromJson(row),
  ];

  @override
  Future<MedicalCertificate> issueCertificate(CertificateDraft draft) =>
      _api.post(
        'clinical/certificates/',
        body: draft.toJson(),
        decode: (json) => MedicalCertificate.fromJson(asMap(json)),
      );

  @override
  Future<List<Referral>> referrals(int patientId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/referrals/',
      query: {'patient': patientId},
    ))
      Referral.fromJson(row),
  ];

  @override
  Future<Referral> refer(ReferralDraft draft) => _api.post(
    'clinical/referrals/',
    body: draft.toJson(),
    decode: (json) => Referral.fromJson(asMap(json)),
  );

  @override
  Future<Referral> setReferralStatus(int id, String status) => _api.patch(
    'clinical/referrals/$id/',
    body: {'status': status},
    decode: (json) => Referral.fromJson(asMap(json)),
  );

  @override
  Future<List<ImmunizationDose>> immunizations(int patientId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/immunizations/',
      query: {'patient': patientId},
    ))
      ImmunizationDose.fromJson(row),
  ];

  @override
  Future<ImmunizationDose> recordDose(int patientId, DoseDraft draft) =>
      _api.post(
        'clinical/immunizations/',
        body: draft.toJson(patientId: patientId),
        decode: (json) => ImmunizationDose.fromJson(asMap(json)),
      );

  @override
  Future<ImmunizationDose> correctDose(int id, DoseDraft draft) => _api.patch(
    'clinical/immunizations/$id/',
    body: draft.toJson(),
    decode: (json) => ImmunizationDose.fromJson(asMap(json)),
  );

  @override
  Future<List<ServiceOrder>> serviceOrders(int visitId) async => [
    for (final row in await getAllRows(
      _api,
      'clinical/service-orders/',
      query: {'visit': visitId},
    ))
      ServiceOrder.fromJson(row),
  ];

  @override
  Future<ServiceOrder> saveServiceOrder(ServiceOrderDraft draft, {int? id}) {
    ServiceOrder decode(Object? json) => ServiceOrder.fromJson(asMap(json));
    return id == null
        ? _api.post(
            'clinical/service-orders/',
            body: draft.toJson(),
            decode: decode,
          )
        : _api.patch(
            'clinical/service-orders/$id/',
            body: draft.toJson(),
            decode: decode,
          );
  }

  @override
  Future<void> removeServiceOrder(int id, String reason) => _api.delete(
    'clinical/service-orders/$id/',
    body: {'reason': reason.trim()},
  );

  @override
  Future<List<CatalogueService>> serviceCatalogue(int hospitalId) => _api.get(
    'billing/price-list/catalogue/',
    query: {'hospital': hospitalId},
    decode: (json) => [
      for (final row in readRows(json))
        (
          name: readText(row['name']) ?? '',
          category: readText(row['category']) ?? '',
        ),
    ],
  );

  @override
  Future<List<FormularyMedicine>> formulary(int hospitalId) => _api.get(
    'pharmacy/formulary/',
    query: {'hospital': hospitalId},
    decode: (json) => [
      for (final row in readRows(json))
        (
          name: readText(row['name']) ?? '',
          genericName: readText(row['generic_name']) ?? '',
          inStock: row['in_stock'] == true,
        ),
    ],
  );
}
