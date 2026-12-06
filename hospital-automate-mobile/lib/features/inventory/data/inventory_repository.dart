import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';
import 'inventory_items.dart';
import 'purchase_orders.dart';
import 'requisitions.dart';
import 'stock_movements.dart';

export 'inventory_items.dart';
export 'purchase_orders.dart';
export 'requisitions.dart';
export 'stock_movements.dart';

/// Roles that change the store (web STORE_ROLES; procurement/views.py).
const storeRoles = {'Admin', 'Hospital Manager', 'Inventory Staff'};

/// Roles that raise requisitions (web REQUESTER_ROLES).
const requesterRoles = {...storeRoles, 'Pharmacist', 'Nurse'};

/// A supplier of the hospital (`procurement/suppliers/`).
@immutable
class Supplier {
  const Supplier({
    required this.id,
    required this.name,
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.isActive = true,
  });

  factory Supplier.fromJson(Map<String, Object?> json) => Supplier(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    contactPerson: readText(json['contact_person']) ?? '',
    phone: readText(json['phone']) ?? '',
    email: readText(json['email']) ?? '',
    address: readText(json['address']) ?? '',
    isActive: json['is_active'] != false,
  );

  final int id;
  final String name;
  final String contactPerson;
  final String phone;
  final String email;
  final String address;

  /// Inactive suppliers are not offered for new purchase orders.
  final bool isActive;
}

/// The web suppliers form.
@immutable
class SupplierDraft {
  const SupplierDraft({
    required this.name,
    this.contactPerson = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.isActive = true,
  });

  final String name;
  final String contactPerson;
  final String phone;
  final String email;
  final String address;
  final bool isActive;

  Map<String, Object?> toJson(int hospitalId) => {
    'name': name.trim(),
    'contact_person': contactPerson.trim(),
    'phone': phone.trim(),
    'email': email.trim(),
    'address': address.trim(),
    'is_active': isActive,
    'hospital': hospitalId,
  };
}

/// The store side of inventory (web Inventory page). Items are the
/// pharmacy's medicines (`pharmacy/`); see PharmacyRepository.medicines.
abstract interface class InventoryRepository {
  Future<List<Supplier>> suppliers(int hospitalId);

  /// Adds ([id] null) or changes a supplier.
  Future<Supplier> saveSupplier(SupplierDraft draft, int hospitalId, {int? id});

  /// A manual stock change, recorded as a stock transaction with [reason].
  Future<void> adjustStock({
    required int medicineId,
    required bool add,
    required int quantity,
    required String reason,
  });

  Future<List<PurchaseOrder>> purchases(int hospitalId);

  Future<PurchaseOrder> createPurchase(
    PurchaseOrderDraft draft,
    int hospitalId,
  );

  /// Receives goods against an order: the server adds the stock.
  Future<void> receivePurchase(
    int id,
    GoodsReceiptDraft receipt,
    int hospitalId,
  );

  Future<void> cancelPurchase(int id, String reason, int hospitalId);

  Future<List<Requisition>> requisitions(int hospitalId);

  Future<void> raiseRequisition(RequisitionDraft draft, int hospitalId);

  /// Approves, or rejects with [note]. The server refuses the requester.
  Future<void> decideRequisition(
    int id, {
    required bool approve,
    String note = '',
    required int hospitalId,
  });

  /// Orders an approved requisition from [supplierId] at [costs].
  Future<void> orderRequisition(
    int id, {
    required int supplierId,
    required LineCosts costs,
    required int hospitalId,
  });

  Future<List<Quotation>> quotations(int hospitalId, int requisitionId);

  Future<void> saveQuotation(QuotationDraft draft, int hospitalId);

  /// Accepting a quotation places its purchase order.
  Future<void> acceptQuotation(int id, int hospitalId);

  Future<List<StockIssue>> stockIssues(int hospitalId);

  Future<void> issueStock(StockIssueDraft draft, int hospitalId);

  /// Received lines with stock still open for return or settling.
  Future<List<ReceivedLine>> receivedLines(int hospitalId);

  Future<void> returnToSupplier({
    required int lineId,
    required int quantity,
    required String reason,
    required int hospitalId,
  });

  Future<void> settleConsignment({
    required int lineId,
    required int quantity,
    required String reference,
    required int hospitalId,
  });

  /// Adds an item ([id] null) or changes one (`pharmacy/`).
  Future<void> saveItem(InventoryItemDraft draft, int hospitalId, {int? id});

  Future<void> deleteItem(int id);

  /// The hospital's stock ledger, newest first.
  Future<List<StockTransaction>> stockHistory(int hospitalId);
}

class ApiInventoryRepository implements InventoryRepository {
  ApiInventoryRepository(this._api);

  final ApiClient _api;
  static const _suppliers = 'procurement/suppliers/';

  @override
  Future<List<Supplier>> suppliers(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _suppliers,
      query: {'hospital': hospitalId},
    ))
      Supplier.fromJson(row),
  ];

  @override
  Future<Supplier> saveSupplier(
    SupplierDraft draft,
    int hospitalId, {
    int? id,
  }) {
    Supplier decode(Object? json) => Supplier.fromJson(asMap(json));
    final body = draft.toJson(hospitalId);
    return id == null
        ? _api.post(_suppliers, body: body, decode: decode)
        : _api.patch(
            '$_suppliers$id/?hospital=$hospitalId',
            body: body,
            decode: decode,
          );
  }

  @override
  Future<void> adjustStock({
    required int medicineId,
    required bool add,
    required int quantity,
    required String reason,
  }) => _api.post(
    'procurement/stock-transactions/adjust/',
    body: {
      'medicine': medicineId,
      'type': add ? 'add' : 'remove',
      'quantity': quantity,
      'reason': reason.trim().isEmpty ? 'Manual stock update' : reason.trim(),
    },
    decode: (_) {},
  );

  static const _purchases = 'procurement/purchases/';

  @override
  Future<List<PurchaseOrder>> purchases(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _purchases,
      query: {'hospital': hospitalId},
    ))
      PurchaseOrder.fromJson(row),
  ];

  @override
  Future<PurchaseOrder> createPurchase(
    PurchaseOrderDraft draft,
    int hospitalId,
  ) => _api.post(
    _purchases,
    body: draft.toJson(hospitalId),
    decode: (json) => PurchaseOrder.fromJson(asMap(json)),
  );

  @override
  Future<void> receivePurchase(
    int id,
    GoodsReceiptDraft receipt,
    int hospitalId,
  ) => _api.post(
    '$_purchases$id/receive/?hospital=$hospitalId',
    body: receipt.toJson(),
    decode: (_) {},
  );

  @override
  Future<void> cancelPurchase(int id, String reason, int hospitalId) =>
      _api.post(
        '$_purchases$id/cancel/?hospital=$hospitalId',
        body: {'reason': reason.trim()},
        decode: (_) {},
      );

  static const _requisitions = 'procurement/requisitions/';
  static const _quotations = 'procurement/quotations/';

  @override
  Future<List<Requisition>> requisitions(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _requisitions,
      query: {'hospital': hospitalId},
    ))
      Requisition.fromJson(row),
  ];

  @override
  Future<void> raiseRequisition(RequisitionDraft draft, int hospitalId) =>
      _api.post(
        '$_requisitions?hospital=$hospitalId',
        body: draft.toJson(),
        decode: (_) {},
      );

  @override
  Future<void> decideRequisition(
    int id, {
    required bool approve,
    String note = '',
    required int hospitalId,
  }) => _api.post(
    '$_requisitions$id/${approve ? 'approve' : 'reject'}/?hospital=$hospitalId',
    body: {'note': note.trim()},
    decode: (_) {},
  );

  @override
  Future<void> orderRequisition(
    int id, {
    required int supplierId,
    required LineCosts costs,
    required int hospitalId,
  }) => _api.post(
    '$_requisitions$id/order/?hospital=$hospitalId',
    body: {
      'supplier': supplierId,
      'unit_costs': [
        for (final MapEntry(:key, :value) in costs.entries)
          {'item': key, 'unit_cost': value.toStringAsFixed(2)},
      ],
    },
    decode: (_) {},
  );

  @override
  Future<List<Quotation>> quotations(int hospitalId, int requisitionId) async =>
      [
        for (final row in await getAllRows(
          _api,
          _quotations,
          query: {'hospital': hospitalId, 'requisition': requisitionId},
        ))
          Quotation.fromJson(row),
      ];

  @override
  Future<void> saveQuotation(QuotationDraft draft, int hospitalId) => _api.post(
    '$_quotations?hospital=$hospitalId',
    body: draft.toJson(),
    decode: (_) {},
  );

  @override
  Future<void> acceptQuotation(int id, int hospitalId) => _api.post(
    '$_quotations$id/accept/?hospital=$hospitalId',
    body: const <String, Object?>{},
    decode: (_) {},
  );

  @override
  Future<List<StockIssue>> stockIssues(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      'procurement/stock-issues/',
      query: {'hospital': hospitalId},
    ))
      StockIssue.fromJson(row),
  ];

  @override
  Future<void> issueStock(StockIssueDraft draft, int hospitalId) => _api.post(
    'procurement/stock-issues/?hospital=$hospitalId',
    body: draft.toJson(),
    decode: (_) {},
  );

  @override
  Future<List<ReceivedLine>> receivedLines(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      'procurement/grn-items/',
      query: {'hospital': hospitalId},
    ))
      if (ReceivedLine.fromJson(row) case final line when line.openQuantity > 0)
        line,
  ];

  @override
  Future<void> returnToSupplier({
    required int lineId,
    required int quantity,
    required String reason,
    required int hospitalId,
  }) => _api.post(
    'procurement/supplier-returns/?hospital=$hospitalId',
    body: {
      'receipt_item': lineId,
      'quantity': quantity,
      'reason': reason.trim(),
    },
    decode: (_) {},
  );

  @override
  Future<void> settleConsignment({
    required int lineId,
    required int quantity,
    required String reference,
    required int hospitalId,
  }) => _api.post(
    'procurement/consignment-settlements/?hospital=$hospitalId',
    body: {
      'receipt_item': lineId,
      'quantity': quantity,
      'reference': reference.trim(),
    },
    decode: (_) {},
  );

  @override
  Future<void> saveItem(InventoryItemDraft draft, int hospitalId, {int? id}) =>
      id == null
      ? _api.post(
          'pharmacy/',
          body: {...draft.toJson(), 'hospital': hospitalId},
          decode: (_) {},
        )
      : _api.patch('pharmacy/$id/', body: draft.toJson(), decode: (_) {});

  @override
  Future<void> deleteItem(int id) => _api.delete('pharmacy/$id/');

  @override
  Future<List<StockTransaction>> stockHistory(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      'procurement/stock-transactions/',
      query: {'hospital': hospitalId},
    ))
      StockTransaction.fromJson(row),
  ];
}
