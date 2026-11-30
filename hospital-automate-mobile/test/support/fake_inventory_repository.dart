import 'package:hms_mobile/features/inventory/data/inventory_repository.dart';

// Synthetic data only. The store's suppliers and stock changes in tests.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    List<Supplier> suppliers = const [],
    List<PurchaseOrder> purchases = const [],
  }) : supplierRows = [...suppliers],
       purchaseRows = [...purchases];

  List<Supplier> supplierRows;
  List<PurchaseOrder> purchaseRows;
  final List<PurchaseOrderDraft> createdPurchases = [];
  final List<({int id, GoodsReceiptDraft receipt})> receipts = [];
  final List<({int id, String reason})> cancellations = [];
  Object? writeError;
  final List<({SupplierDraft draft, int? id})> savedSuppliers = [];
  final List<({int medicine, bool add, int quantity, String reason})>
  adjustments = [];

  @override
  Future<List<Supplier>> suppliers(int hospitalId) async => supplierRows;

  @override
  Future<Supplier> saveSupplier(
    SupplierDraft draft,
    int hospitalId, {
    int? id,
  }) async {
    savedSuppliers.add((draft: draft, id: id));
    if (writeError != null) throw writeError!;
    final supplier = Supplier(
      id: id ?? 50 + savedSuppliers.length,
      name: draft.name,
      contactPerson: draft.contactPerson,
      phone: draft.phone,
      email: draft.email,
      isActive: draft.isActive,
    );
    supplierRows = [
      for (final s in supplierRows)
        if (s.id != supplier.id) s,
      supplier,
    ];
    return supplier;
  }

  @override
  Future<void> adjustStock({
    required int medicineId,
    required bool add,
    required int quantity,
    required String reason,
  }) async {
    adjustments.add((
      medicine: medicineId,
      add: add,
      quantity: quantity,
      reason: reason,
    ));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<PurchaseOrder>> purchases(int hospitalId) async => purchaseRows;

  @override
  Future<PurchaseOrder> createPurchase(
    PurchaseOrderDraft draft,
    int hospitalId,
  ) async {
    createdPurchases.add(draft);
    if (writeError != null) throw writeError!;
    final order = PurchaseOrder(
      id: 900 + createdPurchases.length,
      reference: draft.reference,
      status: 'Ordered',
    );
    purchaseRows = [order, ...purchaseRows];
    return order;
  }

  @override
  Future<void> receivePurchase(
    int id,
    GoodsReceiptDraft receipt,
    int hospitalId,
  ) async {
    receipts.add((id: id, receipt: receipt));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> cancelPurchase(int id, String reason, int hospitalId) async {
    cancellations.add((id: id, reason: reason));
    if (writeError != null) throw writeError!;
  }
}
