import 'package:hms_mobile/features/inventory/data/inventory_repository.dart';

// Synthetic data only. The store's suppliers and stock changes in tests.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    List<Supplier> suppliers = const [],
    List<PurchaseOrder> purchases = const [],
    List<Requisition> requisitions = const [],
    Map<int, List<Quotation>> quotations = const {},
    List<StockIssue> issues = const [],
    List<ReceivedLine> receivedLines = const [],
    List<StockTransaction> history = const [],
  }) : historyRows = [...history],
       issueRows = [...issues],
       receivedRows = [...receivedLines],
       supplierRows = [...suppliers],
       purchaseRows = [...purchases],
       requisitionRows = [...requisitions],
       quotationRows = {...quotations};

  List<Requisition> requisitionRows;
  Map<int, List<Quotation>> quotationRows;
  final List<RequisitionDraft> raised = [];
  final List<({int id, bool approve, String note})> decisions = [];
  final List<({int id, int supplier, LineCosts costs})> requisitionOrders = [];
  final List<QuotationDraft> savedQuotations = [];
  final List<int> acceptedQuotations = [];
  List<StockIssue> issueRows;
  List<StockTransaction> historyRows;
  final List<({InventoryItemDraft draft, int? id})> savedItems = [];
  final List<int> deletedItems = [];
  List<ReceivedLine> receivedRows;
  final List<StockIssueDraft> issued = [];
  final List<({int line, int quantity, String reason})> supplierReturns = [];
  final List<({int line, int quantity, String reference})> settlements = [];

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

  @override
  Future<List<Requisition>> requisitions(int hospitalId) async =>
      requisitionRows;

  @override
  Future<void> raiseRequisition(RequisitionDraft draft, int hospitalId) async {
    raised.add(draft);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> decideRequisition(
    int id, {
    required bool approve,
    String note = '',
    required int hospitalId,
  }) async {
    decisions.add((id: id, approve: approve, note: note));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> orderRequisition(
    int id, {
    required int supplierId,
    required LineCosts costs,
    required int hospitalId,
  }) async {
    requisitionOrders.add((id: id, supplier: supplierId, costs: costs));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<Quotation>> quotations(int hospitalId, int requisitionId) async =>
      quotationRows[requisitionId] ?? const [];

  @override
  Future<void> saveQuotation(QuotationDraft draft, int hospitalId) async {
    savedQuotations.add(draft);
    if (writeError != null) throw writeError!;
    quotationRows = {
      ...quotationRows,
      draft.requisitionId: [
        ...?quotationRows[draft.requisitionId],
        Quotation(
          id: 700 + savedQuotations.length,
          status: 'Received',
          supplierName: 'Supplier ${draft.supplierId}',
        ),
      ],
    };
  }

  @override
  Future<void> acceptQuotation(int id, int hospitalId) async {
    acceptedQuotations.add(id);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<StockIssue>> stockIssues(int hospitalId) async => issueRows;

  @override
  Future<void> issueStock(StockIssueDraft draft, int hospitalId) async {
    issued.add(draft);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<ReceivedLine>> receivedLines(int hospitalId) async =>
      receivedRows;

  @override
  Future<void> returnToSupplier({
    required int lineId,
    required int quantity,
    required String reason,
    required int hospitalId,
  }) async {
    supplierReturns.add((line: lineId, quantity: quantity, reason: reason));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> settleConsignment({
    required int lineId,
    required int quantity,
    required String reference,
    required int hospitalId,
  }) async {
    settlements.add((line: lineId, quantity: quantity, reference: reference));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> saveItem(
    InventoryItemDraft draft,
    int hospitalId, {
    int? id,
  }) async {
    savedItems.add((draft: draft, id: id));
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> deleteItem(int id) async {
    deletedItems.add(id);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<StockTransaction>> stockHistory(int hospitalId) async =>
      historyRows;
}
