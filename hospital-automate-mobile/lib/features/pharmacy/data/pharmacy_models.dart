import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// One stock batch of a medicine (`pharmacy/`, MedicineSerializer). Each
/// batch is its own row; the quantity is the server's, never computed here.
@immutable
class Medicine {
  const Medicine({
    required this.id,
    required this.name,
    required this.quantity,
    this.genericName,
    this.category,
    this.batch,
    this.price,
    this.mrp,
    this.expiryDate,
    this.status,
    this.manufacturer,
    this.unit,
    this.reorderLevel,
    this.drugSchedule,
    this.supplierName,
    this.supplierId,
  });

  factory Medicine.fromJson(Map<String, Object?> json) => Medicine(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    quantity: readInt(json['quantity']) ?? 0,
    genericName: readText(json['generic_name']),
    category: readText(json['category']),
    batch: readText(json['batch']),
    price: readMoney(json['price']),
    mrp: readMoney(json['mrp']),
    expiryDate: readDate(json['expiry_date']),
    status: readText(json['status']),
    manufacturer: readText(json['manufacturer']),
    unit: readText(json['unit']),
    reorderLevel: readInt(json['reorder_level']),
    drugSchedule: readText(json['drug_schedule']),
    supplierName: readText(json['supplier_name']),
    supplierId: readInt(json['supplier']),
  );

  final int id;
  final String name;
  final int quantity;
  final String? genericName;
  final String? category;
  final String? batch;
  final double? price;
  final double? mrp;
  final DateTime? expiryDate;
  final String? status;
  final String? manufacturer;
  final String? unit;
  final int? reorderLevel;

  /// "", H, H1, X or NDPS (Drugs and Cosmetics Rules).
  final String? drugSchedule;
  final String? supplierName;

  /// The usual supplier (`procurement/suppliers/`), when one is set.
  final int? supplierId;

  /// The server refuses to dispense a batch that expired before [today].
  bool isExpired(DateTime today) =>
      expiryDate != null && expiryDate!.isBefore(today);

  bool get isOutOfStock => quantity == 0;

  /// The same rule as the pharmacy KPIs (reports/services.py): at or below
  /// the reorder level, but not empty.
  bool get isLowStock =>
      quantity > 0 && reorderLevel != null && quantity <= reorderLevel!;
}

/// Stock levels the pharmacy KPI endpoint counts (`reports/analytics/pharmacy/`).
@immutable
class PharmacyStockSummary {
  const PharmacyStockSummary({
    this.totalMedicines,
    this.lowStock,
    this.outOfStock,
    this.expiringSoon,
    this.expired,
  });

  factory PharmacyStockSummary.fromJson(Map<String, Object?> json) =>
      PharmacyStockSummary(
        totalMedicines: readInt(json['total_medicines']),
        lowStock: readInt(json['low_stock']),
        outOfStock: readInt(json['out_of_stock']),
        expiringSoon: readInt(json['expiring_soon']),
        expired: readInt(json['expired']),
      );

  /// Medicine batches on record at this hospital.
  final int? totalMedicines;
  final int? lowStock;
  final int? outOfStock;

  /// In stock and expiring within 30 days.
  final int? expiringSoon;

  /// Expired but still holding stock.
  final int? expired;

  int? get inStock => totalMedicines == null || outOfStock == null
      ? null
      : totalMedicines! - outOfStock!;
}

/// A pharmacy sale (`pharmacy-sales/`, SaleSerializer): one batch issued.
@immutable
class PharmacySale {
  const PharmacySale({
    required this.id,
    required this.quantity,
    this.medicineId,
    this.medicineName,
    this.patientName,
    this.prescriptionId,
    this.prescriptionItemId,
    this.total,
    this.substitutedFor,
    this.returnedQuantity,
    this.invoiceNumber,
    this.createdAt,
  });

  factory PharmacySale.fromJson(Map<String, Object?> json) => PharmacySale(
    id: readInt(json['id']) ?? 0,
    quantity: readInt(json['quantity']) ?? 0,
    medicineId: readInt(json['medicine']),
    medicineName: readText(json['medicine_name']),
    patientName: readText(json['patient_name']),
    prescriptionId: readInt(json['prescription']),
    prescriptionItemId: readInt(json['prescription_item']),
    total: readMoney(json['total']),
    substitutedFor: readText(json['substituted_for']),
    returnedQuantity: readInt(json['returned_quantity']),
    invoiceNumber: readText(json['invoice_number']),
    createdAt: readDateTime(json['created_at']),
  );

  final int id;
  final int quantity;
  final int? medicineId;
  final String? medicineName;
  final String? patientName;
  final int? prescriptionId;
  final int? prescriptionItemId;
  final double? total;

  /// Set when a same-salt brand was given instead of the prescribed one.
  final String? substitutedFor;
  final int? returnedQuantity;
  final String? invoiceNumber;
  final DateTime? createdAt;
}

/// One row of the append-only stock ledger (`procurement/stock-transactions/`).
@immutable
class StockMovement {
  const StockMovement({
    required this.id,
    required this.type,
    required this.quantity,
    this.medicineId,
    this.medicineName,
    this.reason,
    this.reference,
    this.createdAt,
  });

  factory StockMovement.fromJson(Map<String, Object?> json) => StockMovement(
    id: readInt(json['id']) ?? 0,
    type: readText(json['transaction_type']) ?? '',
    quantity: readInt(json['quantity']) ?? 0,
    medicineId: readInt(json['medicine']),
    medicineName: readText(json['medicine_name']),
    reason: readText(json['reason']),
    reference: readText(json['reference']),
    createdAt: readDateTime(json['created_at']),
  );

  /// IN, OUT or ADJUST (StockTransaction.TYPE_CHOICES).
  final String type;
  final int id;
  final int quantity;
  final int? medicineId;
  final String? medicineName;
  final String? reason;
  final String? reference;
  final DateTime? createdAt;
}

/// What the server answered to `pharmacy-sales/dispense-prescription/`.
@immutable
class DispenseResult {
  const DispenseResult({
    required this.prescriptionId,
    required this.status,
    required this.remaining,
    required this.sales,
    this.invoiceNumber,
    this.invoiceTotal,
  });

  factory DispenseResult.fromJson(Map<String, Object?> json) {
    final invoice = asMap(json['invoice']);
    return DispenseResult(
      prescriptionId: readInt(json['prescription']) ?? 0,
      status: readText(json['status']) ?? '',
      remaining: {
        for (final entry in asMap(json['remaining']).entries)
          if (int.tryParse(entry.key) != null)
            int.parse(entry.key): readInt(entry.value) ?? 0,
      },
      sales: [
        for (final row in readRows(json['sales'])) PharmacySale.fromJson(row),
      ],
      invoiceNumber: readText(invoice['invoice_number']),
      invoiceTotal: readMoney(invoice['total']),
    );
  }

  final int prescriptionId;
  final String status;

  /// Prescription item id → quantity still to be issued.
  final Map<int, int> remaining;
  final List<PharmacySale> sales;

  /// The patient bill the medicines were charged on, when there is one.
  final String? invoiceNumber;
  final double? invoiceTotal;

  bool get isComplete => remaining.values.every((left) => left == 0);
}

/// Prescription statuses on the pharmacy queue (web PrescriptionQueue.jsx).
abstract final class PharmacyQueue {
  static const toDispense = ['Confirmed', 'Pending', 'Partially Dispensed'];
  static const awaitingVerification = ['Pending Verification'];
  static const dispensed = ['Dispensed'];

  /// Statuses the server refuses to dispense (pharmacy/dispensing.py).
  static const blocked = {'Cancelled', 'Pending Verification'};
}

/// What `pharmacy-sales/:id/return/` answers (F5/F9): the refund, and the
/// bill it was taken off when the sale was billed.
@immutable
class SaleReturnResult {
  const SaleReturnResult({
    this.refundAmount,
    this.invoiceRefund,
    this.invoiceNumber,
  });

  factory SaleReturnResult.fromJson(Map<String, Object?> json) {
    final invoice = json['invoice'];
    return SaleReturnResult(
      refundAmount: readMoney(json['refund_amount']),
      invoiceRefund: readMoney(json['invoice_refund']),
      invoiceNumber: invoice is Map
          ? readText(invoice['invoice_number'])
          : null,
    );
  }

  final double? refundAmount;
  final double? invoiceRefund;
  final String? invoiceNumber;
}

/// One line of the Schedule H1 register (P1-10; Schedule H1, X and NDPS).
@immutable
class H1RegisterRow {
  const H1RegisterRow({
    required this.sale,
    this.date = '',
    this.patient = '',
    this.patientUhid = '',
    this.prescriber = '',
    this.prescriberRegistration = '',
    this.medicine = '',
    this.schedule = '',
    this.batch = '',
    this.quantity = 0,
  });

  factory H1RegisterRow.fromJson(Map<String, Object?> json) => H1RegisterRow(
    sale: readText(json['sale']) ?? '',
    date: readText(json['date']) ?? '',
    patient: readText(json['patient']) ?? '',
    patientUhid: readText(json['patient_uhid']) ?? '',
    prescriber: readText(json['prescriber']) ?? '',
    prescriberRegistration: readText(json['prescriber_registration']) ?? '',
    medicine: readText(json['medicine']) ?? '',
    schedule: readText(json['schedule']) ?? '',
    batch: readText(json['batch']) ?? '',
    quantity: readInt(json['quantity']) ?? 0,
  );

  final String sale;
  final String date;
  final String patient;
  final String patientUhid;
  final String prescriber;
  final String prescriberRegistration;
  final String medicine;
  final String schedule;
  final String batch;
  final int quantity;
}

/// One medicine line copied from a paper prescription (F13).
@immutable
class PaperLine {
  const PaperLine({
    required this.name,
    this.dosage = '',
    this.frequency = '',
    this.duration = '',
    this.instructions = '',
    this.quantity = 1,
  });

  final String name;
  final String dosage;
  final String frequency;
  final String duration;
  final String instructions;
  final int quantity;

  Map<String, Object?> toJson() => {
    'name': name.trim(),
    'dosage': dosage.trim(),
    'frequency': frequency.trim(),
    'duration': duration.trim(),
    'instructions': instructions.trim(),
    'quantity': quantity,
  };
}

/// Web TranscribeDialog: a signed paper prescription copied exactly. The
/// server saves it Pending Verification; someone else must release it.
@immutable
class PaperPrescriptionDraft {
  const PaperPrescriptionDraft({
    required this.patientId,
    required this.paperDate,
    required this.lines,
    this.doctorId,
    this.prescriberName = '',
    this.prescriberRegistration = '',
  });

  final int patientId;

  /// A doctor of this hospital, or null for an outside prescriber.
  final int? doctorId;
  final String prescriberName;
  final String prescriberRegistration;
  final DateTime paperDate;
  final List<PaperLine> lines;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'patient': patientId,
    'doctor': doctorId,
    'original_prescriber_name': doctorId == null ? prescriberName.trim() : '',
    'original_prescriber_registration': doctorId == null
        ? prescriberRegistration.trim()
        : '',
    'original_prescription_date': isoDay(paperDate),
    'items': [for (final line in lines) line.toJson()],
  };

  @override
  String toString() => 'PaperPrescriptionDraft(<redacted>)';
}
