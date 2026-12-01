import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// Roles that add, edit and delete items (server MedicineViewSet).
const itemEditorRoles = {
  'Admin',
  'Hospital Manager',
  'Inventory Staff',
  'Pharmacist',
  'Compounder',
};

/// The web item form's category choices.
const itemCategories = ['Medical Supplies', 'Surgical', 'Equipment', 'General'];

/// The web item form (Inventory.jsx `storeSettings` and the item fields).
@immutable
class InventoryItemDraft {
  const InventoryItemDraft({
    required this.name,
    required this.category,
    required this.quantity,
    this.genericName = '',
    this.unit = '',
    this.reorderLevel = 0,
    this.supplierId,
    this.expiryMonth,
    this.batch = '',
    this.price = 0,
  });

  final String name;
  final String category;
  final int quantity;
  final String genericName;
  final String unit;
  final int reorderLevel;
  final int? supplierId;

  /// Any day of the expiry month; sent as its first day, like the web.
  final DateTime? expiryMonth;

  /// Kept from the item being edited (the form does not change them).
  final String batch;
  final double price;

  Map<String, Object?> toJson() => {
    'name': name.trim(),
    'category': category,
    'batch': batch,
    'quantity': quantity,
    'price': price,
    'expiry_date': expiryMonth == null
        ? null
        : isoDay(DateTime(expiryMonth!.year, expiryMonth!.month)),
    'unit': unit.trim().isEmpty ? 'Unit' : unit.trim(),
    'generic_name': genericName.trim(),
    'reorder_level': reorderLevel < 0 ? 0 : reorderLevel,
    'supplier': supplierId,
  };
}

/// One stock ledger row (`procurement/stock-transactions/`).
@immutable
class StockTransaction {
  const StockTransaction({
    required this.id,
    required this.type,
    required this.quantity,
    this.medicineName = '',
    this.reason = '',
    this.reference = '',
    this.createdAt,
  });

  factory StockTransaction.fromJson(Map<String, Object?> json) =>
      StockTransaction(
        id: readInt(json['id']) ?? 0,
        type: readText(json['transaction_type']) ?? '',
        quantity: readInt(json['quantity']) ?? 0,
        medicineName: readText(json['medicine_name']) ?? '',
        reason: readText(json['reason']) ?? '',
        reference: readText(json['reference']) ?? '',
        createdAt: readDateTime(json['created_at']),
      );

  final int id;

  /// IN, OUT or ADJUSTMENT.
  final String type;
  final int quantity;
  final String medicineName;
  final String reason;
  final String reference;
  final DateTime? createdAt;
}
