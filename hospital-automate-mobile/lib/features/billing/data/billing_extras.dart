import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';
import 'price_list.dart';

export 'price_list.dart';

/// Roles that refund an advance (web REFUND_ROLES).
const advanceRefundRoles = {'Admin', 'Hospital Manager', 'Billing Staff'};

/// Roles that see the billing desk cards (server BILLING_ROLES).
const billingDeskRoles = {
  'Admin',
  'Hospital Manager',
  'Billing Staff',
  'Receptionist',
};

/// One movement on a patient's advance (`AdvanceTransactionSerializer`).
@immutable
class AdvanceMove {
  const AdvanceMove({
    required this.id,
    required this.kind,
    required this.amount,
    this.receiptNumber = '',
    this.invoiceNumber = '',
    this.reference = '',
    this.createdByName = '',
    this.createdAt,
  });

  factory AdvanceMove.fromJson(Map<String, Object?> json) => AdvanceMove(
    id: readInt(json['id']) ?? 0,
    kind: readText(json['kind']) ?? '',
    amount: readMoney(json['amount']) ?? 0,
    receiptNumber: readText(json['receipt_number']) ?? '',
    invoiceNumber: readText(json['invoice_number']) ?? '',
    reference: readText(json['reference']) ?? '',
    createdByName: readText(json['created_by_name']) ?? '',
    createdAt: readDateTime(json['created_at']),
  );

  final int id;

  /// deposit, applied, returned or refund.
  final String kind;
  final double amount;
  final String receiptNumber;
  final String invoiceNumber;
  final String reference;
  final String createdByName;
  final DateTime? createdAt;
}

/// A patient's advance account (`billing/advances/`): the balance the server
/// keeps and its ledger.
@immutable
class AdvanceAccount {
  const AdvanceAccount({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.balance,
    this.moves = const [],
  });

  factory AdvanceAccount.fromJson(Map<String, Object?> json) => AdvanceAccount(
    id: readInt(json['id']) ?? 0,
    patientId: readInt(json['patient']) ?? 0,
    patientName: readText(json['patient_name']) ?? '',
    balance: readMoney(json['balance']) ?? 0,
    moves: [
      for (final row in readRows(json['transactions']))
        AdvanceMove.fromJson(row),
    ],
  );

  final int id;
  final int patientId;
  final String patientName;
  final double balance;
  final List<AdvanceMove> moves;

  bool get hasBalance => balance > 0;
}

/// Money in, applied or out of an advance. [amount] is a decimal string
/// ("500.00"); the idempotency key keeps a double tap from counting twice.
typedef AdvanceDeposit = ({
  int patientId,
  String amount,
  String method,
  String reference,
  String idempotencyKey,
});

typedef AdvanceRefund = ({
  int accountId,
  String amount,
  String method,
  String reason,
  String idempotencyKey,
});

typedef AdvanceApplication = ({
  int invoiceId,
  String amount,
  String idempotencyKey,
});

/// Billing desk work beyond invoices (web billing page cards).
abstract interface class BillingExtrasRepository {
  Future<List<AdvanceAccount>> advances(int hospitalId);

  Future<void> depositAdvance(AdvanceDeposit deposit, int hospitalId);

  /// Pays part of a bill from the patient's advance.
  Future<void> applyAdvance(AdvanceApplication application);

  Future<void> refundAdvance(AdvanceRefund refund);

  /// Prices in force today.
  Future<List<PriceEntry>> prices(int hospitalId);

  Future<void> addPrice(PriceDraft draft, int hospitalId);

  /// Closes a price today; bills already made keep it.
  Future<void> retirePrice(int id);

  /// Work not billed since [since] (the server looks at most 90 days back).
  Future<List<UnbilledWork>> unbilled(int hospitalId, {DateTime? since});

  /// Bills priced work, or exactly [items] (kind, id); how many were billed.
  Future<int> chargeUnbilled(
    int hospitalId, {
    DateTime? since,
    List<({String kind, int id})>? items,
  });
}

class ApiBillingExtrasRepository implements BillingExtrasRepository {
  ApiBillingExtrasRepository(this._api);

  final ApiClient _api;
  static const _advances = 'billing/advances/';

  @override
  Future<List<AdvanceAccount>> advances(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _advances,
      query: {'hospital': hospitalId},
    ))
      AdvanceAccount.fromJson(row),
  ];

  @override
  Future<void> depositAdvance(AdvanceDeposit deposit, int hospitalId) =>
      _api.post(
        '${_advances}deposit/',
        body: {
          'hospital': hospitalId,
          'patient': deposit.patientId,
          'amount': deposit.amount,
          'payment_method': deposit.method,
          'reference': deposit.reference.trim(),
          'idempotency_key': deposit.idempotencyKey,
        },
        decode: (_) {},
      );

  @override
  Future<void> applyAdvance(AdvanceApplication application) => _api.post(
    'billing/invoices/${application.invoiceId}/apply-advance/',
    body: {
      'amount': application.amount,
      'idempotency_key': application.idempotencyKey,
    },
    decode: (_) {},
  );

  @override
  Future<void> refundAdvance(AdvanceRefund refund) => _api.post(
    '$_advances${refund.accountId}/refund/',
    body: {
      'amount': refund.amount,
      'reason': refund.reason.trim(),
      'payment_method': refund.method,
      'idempotency_key': refund.idempotencyKey,
    },
    decode: (_) {},
  );

  static const _prices = 'billing/price-list/';

  @override
  Future<List<PriceEntry>> prices(int hospitalId) async => [
    for (final row in await getAllRows(
      _api,
      _prices,
      query: {'hospital': hospitalId, 'current': 1},
    ))
      PriceEntry.fromJson(row),
  ];

  @override
  Future<void> addPrice(PriceDraft draft, int hospitalId) =>
      _api.post(_prices, body: draft.toJson(hospitalId), decode: (_) {});

  @override
  Future<void> retirePrice(int id) => _api.post(
    '$_prices$id/retire/',
    body: const <String, Object?>{},
    decode: (_) {},
  );

  @override
  Future<List<UnbilledWork>> unbilled(int hospitalId, {DateTime? since}) =>
      _api.get(
        '${_prices}unbilled/',
        query: {
          'hospital': hospitalId,
          if (since != null) 'since': isoDay(since),
        },
        decode: (json) => [
          for (final row in readRows(asMap(json)['results']))
            UnbilledWork.fromJson(row),
        ],
      );

  @override
  Future<int> chargeUnbilled(
    int hospitalId, {
    DateTime? since,
    List<({String kind, int id})>? items,
  }) => _api.post(
    '${_prices}charge-unbilled/?hospital=$hospitalId',
    body: {
      if (since != null) 'since': isoDay(since),
      if (items != null)
        'items': [
          for (final item in items) {'kind': item.kind, 'id': item.id},
        ],
    },
    decode: (json) => readRows(asMap(json)['charged']).length,
  );
}
