import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// Roles that change the store (web STORE_ROLES; procurement/views.py).
const storeRoles = {'Admin', 'Hospital Manager', 'Inventory Staff'};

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
}
