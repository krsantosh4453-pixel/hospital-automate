import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// Roles that cancel purchase orders (web APPROVER_ROLES).
const approverRoles = {'Admin', 'Hospital Manager'};

/// Orders that can still take goods (web RECEIVABLE).
const receivableStatuses = {'Draft', 'Ordered', 'Partial'};

/// Nothing received yet; the server also refuses once goods arrived.
const cancellableStatuses = {'Draft', 'Ordered'};

/// One line of a purchase order (`PurchaseItemSerializer`).
@immutable
class PurchaseLine {
  const PurchaseLine({
    required this.id,
    required this.medicineName,
    required this.quantityOrdered,
    this.quantityReceived = 0,
    this.lineTotal = 0,
    this.batch = '',
    this.expiryDate,
  });

  factory PurchaseLine.fromJson(Map<String, Object?> json) => PurchaseLine(
    id: readInt(json['id']) ?? 0,
    medicineName: readText(json['medicine_name']) ?? '',
    quantityOrdered: readInt(json['quantity_ordered']) ?? 0,
    quantityReceived: readInt(json['quantity_received']) ?? 0,
    lineTotal: readMoney(json['line_total']) ?? 0,
    batch: readText(json['batch']) ?? '',
    expiryDate: readDate(json['expiry_date']),
  );

  final int id;
  final String medicineName;
  final int quantityOrdered;
  final int quantityReceived;
  final double lineTotal;
  final String batch;
  final DateTime? expiryDate;

  int get remaining {
    final left = quantityOrdered - quantityReceived;
    return left < 0 ? 0 : left;
  }
}

/// A purchase order of the hospital (`procurement/purchases/`).
@immutable
class PurchaseOrder {
  const PurchaseOrder({
    required this.id,
    required this.reference,
    required this.status,
    this.supplierName = '',
    this.purchaseDate,
    this.isConsignment = false,
    this.cancelReason = '',
    this.lines = const [],
  });

  factory PurchaseOrder.fromJson(Map<String, Object?> json) => PurchaseOrder(
    id: readInt(json['id']) ?? 0,
    reference: readText(json['reference']) ?? '',
    status: readText(json['status']) ?? '',
    supplierName: readText(json['supplier_name']) ?? '',
    purchaseDate: readDate(json['purchase_date']),
    isConsignment: json['is_consignment'] == true,
    cancelReason: readText(json['cancel_reason']) ?? '',
    lines: [
      for (final row in readRows(json['items'])) PurchaseLine.fromJson(row),
    ],
  );

  final int id;
  final String reference;
  final String status;
  final String supplierName;
  final DateTime? purchaseDate;
  final bool isConsignment;
  final String cancelReason;
  final List<PurchaseLine> lines;

  double get total => lines.fold(0, (sum, line) => sum + line.lineTotal);

  bool get canReceive =>
      receivableStatuses.contains(status) && lines.isNotEmpty;

  bool get canCancel => cancellableStatuses.contains(status);
}

/// One line of a new order.
typedef OrderLineDraft = ({int medicineId, int quantity, double unitCost});

/// The web "New purchase order" form; orders start as Ordered.
@immutable
class PurchaseOrderDraft {
  const PurchaseOrderDraft({
    required this.supplierId,
    required this.reference,
    required this.purchaseDate,
    required this.lines,
    this.isConsignment = false,
  });

  final int supplierId;
  final String reference;
  final DateTime purchaseDate;
  final bool isConsignment;
  final List<OrderLineDraft> lines;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'supplier': supplierId,
    'reference': reference.trim(),
    'purchase_date': isoDay(purchaseDate),
    'status': 'Ordered',
    'is_consignment': isConsignment,
    'items': [
      for (final line in lines)
        {
          'medicine': line.medicineId,
          'quantity_ordered': line.quantity,
          'unit_cost': line.unitCost.toStringAsFixed(2),
        },
    ],
  };
}

/// One received line of a goods receipt.
typedef ReceiptLineDraft = ({
  int purchaseItemId,
  int quantity,
  String batch,
  DateTime? expiryDate,
});

/// The web "Receive goods" form (a GRN against one order).
@immutable
class GoodsReceiptDraft {
  const GoodsReceiptDraft({
    required this.reference,
    required this.receiptDate,
    required this.lines,
    this.receivedBy = '',
  });

  final String reference;
  final DateTime receiptDate;
  final String receivedBy;
  final List<ReceiptLineDraft> lines;

  Map<String, Object?> toJson() => {
    'reference': reference.trim(),
    'receipt_date': isoDay(receiptDate),
    'received_by': receivedBy.trim(),
    'items': [
      for (final line in lines)
        {
          'purchase_item': line.purchaseItemId,
          'quantity_received': line.quantity,
          'batch': line.batch.trim(),
          'expiry_date': line.expiryDate == null
              ? null
              : isoDay(line.expiryDate!),
        },
    ],
  };
}
