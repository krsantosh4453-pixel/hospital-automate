import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// Stock issued from the store to a department (`procurement/stock-issues/`).
@immutable
class StockIssue {
  const StockIssue({
    required this.id,
    required this.quantity,
    this.createdAt,
    this.departmentName = '',
    this.medicineName = '',
    this.batch = '',
    this.issuedByName = '',
    this.receivedByName = '',
  });

  factory StockIssue.fromJson(Map<String, Object?> json) => StockIssue(
    id: readInt(json['id']) ?? 0,
    quantity: readInt(json['quantity']) ?? 0,
    createdAt: readDateTime(json['created_at']),
    departmentName: readText(json['department_name']) ?? '',
    medicineName: readText(json['medicine_name']) ?? '',
    batch: readText(json['batch']) ?? '',
    issuedByName: readText(json['issued_by_name']) ?? '',
    receivedByName: readText(json['received_by_name']) ?? '',
  );

  final int id;
  final int quantity;
  final DateTime? createdAt;
  final String departmentName;
  final String medicineName;
  final String batch;
  final String issuedByName;
  final String receivedByName;
}

/// The web issue form. [idempotencyKey] makes a retried tap issue once.
@immutable
class StockIssueDraft {
  const StockIssueDraft({
    required this.departmentId,
    required this.medicineId,
    required this.quantity,
    required this.idempotencyKey,
    this.receivedBy = '',
  });

  final int departmentId;
  final int medicineId;
  final int quantity;
  final String receivedBy;
  final String idempotencyKey;

  Map<String, Object?> toJson() => {
    'department': departmentId,
    'medicine': medicineId,
    'quantity': quantity,
    'received_by_name': receivedBy.trim(),
    'idempotency_key': idempotencyKey,
  };
}

/// One received line of a goods receipt (`procurement/grn-items/`), open
/// for return to the supplier or, on consignment, settling as used.
@immutable
class ReceivedLine {
  const ReceivedLine({
    required this.id,
    required this.quantityReceived,
    required this.openQuantity,
    this.receiptReference = '',
    this.supplierName = '',
    this.medicineName = '',
    this.batch = '',
    this.isConsignment = false,
    this.unitCost = 0,
  });

  factory ReceivedLine.fromJson(Map<String, Object?> json) => ReceivedLine(
    id: readInt(json['id']) ?? 0,
    quantityReceived: readInt(json['quantity_received']) ?? 0,
    openQuantity: readInt(json['open_quantity']) ?? 0,
    receiptReference: readText(json['receipt_reference']) ?? '',
    supplierName: readText(json['supplier_name']) ?? '',
    medicineName: readText(json['medicine_name']) ?? '',
    batch: readText(json['batch']) ?? '',
    isConsignment: json['is_consignment'] == true,
    unitCost: readMoney(json['unit_cost']) ?? 0,
  );

  final int id;
  final int quantityReceived;

  /// Received minus returned and settled.
  final int openQuantity;
  final String receiptReference;
  final String supplierName;
  final String medicineName;
  final String batch;
  final bool isConsignment;
  final double unitCost;
}
