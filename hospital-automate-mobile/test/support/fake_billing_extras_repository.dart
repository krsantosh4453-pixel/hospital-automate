import 'package:hms_mobile/features/billing/data/billing_extras.dart';

// Synthetic data only. Advance accounts and the movements sent in tests.
class FakeBillingExtrasRepository implements BillingExtrasRepository {
  FakeBillingExtrasRepository({List<AdvanceAccount> accounts = const []})
    : accountRows = [...accounts];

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
}
