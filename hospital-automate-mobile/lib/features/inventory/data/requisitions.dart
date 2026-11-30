import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// One line of a requisition (`RequisitionItemSerializer`).
@immutable
class RequisitionLine {
  const RequisitionLine({
    required this.id,
    required this.medicineName,
    required this.quantity,
  });

  factory RequisitionLine.fromJson(Map<String, Object?> json) =>
      RequisitionLine(
        id: readInt(json['id']) ?? 0,
        medicineName: readText(json['medicine_name']) ?? '',
        quantity: readInt(json['quantity']) ?? 0,
      );

  final int id;
  final String medicineName;
  final int quantity;
}

/// A purchase requisition (`procurement/requisitions/`): Submitted, then
/// Approved or Rejected by an admin or manager, then Ordered.
@immutable
class Requisition {
  const Requisition({
    required this.id,
    required this.reference,
    required this.status,
    this.departmentName = '',
    this.requestedByName = '',
    this.decisionNote = '',
    this.purchaseReference = '',
    this.lines = const [],
  });

  factory Requisition.fromJson(Map<String, Object?> json) => Requisition(
    id: readInt(json['id']) ?? 0,
    reference: readText(json['reference']) ?? '',
    status: readText(json['status']) ?? '',
    departmentName: readText(json['department_name']) ?? '',
    requestedByName: readText(json['requested_by_name']) ?? '',
    decisionNote: readText(json['decision_note']) ?? '',
    purchaseReference: readText(json['purchase_reference']) ?? '',
    lines: [
      for (final row in readRows(json['items'])) RequisitionLine.fromJson(row),
    ],
  );

  final int id;
  final String reference;
  final String status;
  final String departmentName;
  final String requestedByName;
  final String decisionNote;
  final String purchaseReference;
  final List<RequisitionLine> lines;

  bool get awaitsDecision => status == 'Submitted';
  bool get canOrder => status == 'Approved';
}

/// The web "New requisition" form.
@immutable
class RequisitionDraft {
  const RequisitionDraft({
    required this.lines,
    this.departmentId,
    this.reason = '',
  });

  final int? departmentId;
  final String reason;
  final List<({int medicineId, int quantity})> lines;

  Map<String, Object?> toJson() => {
    'department': departmentId,
    'reason': reason.trim(),
    'items': [
      for (final line in lines)
        {'medicine': line.medicineId, 'quantity': line.quantity},
    ],
  };
}

/// A supplier's quotation for a requisition (`procurement/quotations/`).
@immutable
class Quotation {
  const Quotation({
    required this.id,
    required this.status,
    this.supplierName = '',
    this.validUntil,
    this.total = 0,
  });

  factory Quotation.fromJson(Map<String, Object?> json) => Quotation(
    id: readInt(json['id']) ?? 0,
    status: readText(json['status']) ?? '',
    supplierName: readText(json['supplier_name']) ?? '',
    validUntil: readDate(json['valid_until']),
    total: readMoney(json['total']) ?? 0,
  );

  final int id;
  final String status;
  final String supplierName;
  final DateTime? validUntil;
  final double total;

  bool get canAccept => status == 'Received';
}

/// Unit cost per requisition line id, as typed in the order dialog.
typedef LineCosts = Map<int, double>;

/// The web "Record a quotation" form.
@immutable
class QuotationDraft {
  const QuotationDraft({
    required this.requisitionId,
    required this.supplierId,
    required this.reference,
    required this.costs,
    this.validUntil,
  });

  final int requisitionId;
  final int supplierId;
  final String reference;
  final DateTime? validUntil;
  final LineCosts costs;

  Map<String, Object?> toJson() => {
    'requisition': requisitionId,
    'supplier': supplierId,
    'reference': reference.trim(),
    'valid_until': validUntil == null ? null : isoDay(validUntil!),
    'items': [
      for (final MapEntry(:key, :value) in costs.entries)
        {'requisition_item': key, 'unit_cost': value.toStringAsFixed(2)},
    ],
  };
}
