import 'package:hms_mobile/features/billing/data/billing_extras.dart';

// Synthetic data only. Advance accounts and the movements sent in tests.
class FakeBillingExtrasRepository implements BillingExtrasRepository {
  FakeBillingExtrasRepository({
    List<AdvanceAccount> accounts = const [],
    List<PriceEntry> prices = const [],
    List<UnbilledWork> unbilled = const [],
  }) : accountRows = [...accounts],
       priceRows = [...prices],
       unbilledRows = [...unbilled];

  List<PriceEntry> priceRows;
  List<UnbilledWork> unbilledRows;
  final List<PriceDraft> addedPrices = [];
  final List<int> retiredPrices = [];
  final List<DateTime?> unbilledQueries = [];
  final List<({DateTime? since, List<({String kind, int id})>? items})>
  charges = [];

  List<AdvanceAccount> accountRows;
  Object? writeError;
  final List<AdvanceDeposit> deposits = [];
  final List<AdvanceApplication> applications = [];
  final List<AdvanceRefund> refunds = [];

  @override
  Future<List<AdvanceAccount>> advances(int hospitalId) async => accountRows;

  @override
  Future<void> depositAdvance(AdvanceDeposit deposit, int hospitalId) async {
    deposits.add(deposit);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> applyAdvance(AdvanceApplication application) async {
    applications.add(application);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> refundAdvance(AdvanceRefund refund) async {
    refunds.add(refund);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<PriceEntry>> prices(int hospitalId) async => priceRows;

  @override
  Future<void> addPrice(PriceDraft draft, int hospitalId) async {
    addedPrices.add(draft);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<void> retirePrice(int id) async {
    retiredPrices.add(id);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<List<UnbilledWork>> unbilled(int hospitalId, {DateTime? since}) async {
    unbilledQueries.add(since);
    return unbilledRows;
  }

  @override
  Future<int> chargeUnbilled(
    int hospitalId, {
    DateTime? since,
    List<({String kind, int id})>? items,
  }) async {
    charges.add((since: since, items: items));
    if (writeError != null) throw writeError!;
    final billed = items == null
        ? unbilledRows.where((r) => r.billableInBulk).length
        : items.length;
    unbilledRows = [
      for (final r in unbilledRows)
        if (items == null
            ? !r.billableInBulk
            : !items.any((i) => i.kind == r.kind && i.id == r.id))
          r,
    ];
    return billed;
  }
}
