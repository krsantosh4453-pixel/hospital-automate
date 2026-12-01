import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// Roles that set prices and bill unbilled work (web PRICING_ROLES).
const pricingRoles = {'Admin', 'Hospital Manager'};

/// Price categories, in the web's order (billingLines.js CATEGORY_LABELS).
const priceCategories = [
  'consultation',
  'laboratory',
  'imaging',
  'bed',
  'inpatient',
  'procedure',
  'other',
];

/// A price in force (`billing/price-list/?current=1`).
@immutable
class PriceEntry {
  const PriceEntry({
    required this.id,
    required this.name,
    required this.category,
    this.code = '',
    this.appliesTo = '',
    this.doctorName = '',
    this.unitPrice = 0,
    this.taxRate = 0,
    this.effectiveFrom,
  });

  factory PriceEntry.fromJson(Map<String, Object?> json) => PriceEntry(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    category: readText(json['category']) ?? '',
    code: readText(json['code']) ?? '',
    appliesTo: readText(json['applies_to']) ?? '',
    doctorName: readText(json['doctor_name']) ?? '',
    unitPrice: readMoney(json['unit_price']) ?? 0,
    taxRate: readMoney(json['tax_rate']) ?? 0,
    effectiveFrom: readDate(json['effective_from']),
  );

  final int id;
  final String name;
  final String category;
  final String code;
  final String appliesTo;
  final String doctorName;
  final double unitPrice;
  final double taxRate;
  final DateTime? effectiveFrom;
}

/// The web "Add a price" form. Prices are never edited: a new price for the
/// same service closes the old one on the server.
@immutable
class PriceDraft {
  const PriceDraft({
    required this.category,
    required this.code,
    required this.name,
    required this.unitPrice,
    this.appliesTo = '',
    this.taxRate = '0',
  });

  final String category;
  final String code;
  final String name;
  final String appliesTo;

  /// Decimal strings, as typed and checked ("250.00", "5").
  final String unitPrice;
  final String taxRate;

  Map<String, Object?> toJson(int hospitalId) => {
    'hospital': hospitalId,
    'category': category,
    'code': code.trim(),
    'name': name.trim(),
    'applies_to': appliesTo.trim(),
    'unit_price': unitPrice,
    'tax_rate': taxRate.trim().isEmpty ? '0' : taxRate.trim(),
  };
}

/// Work the server could not bill (`billing/price-list/unbilled/`): no price
/// yet, or a charge left on a cancelled bill.
@immutable
class UnbilledWork {
  const UnbilledWork({
    required this.kind,
    required this.id,
    required this.service,
    required this.priced,
    this.date = '',
    this.source = '',
    this.cancelledInvoice = '',
    this.cancelReason = '',
  });

  factory UnbilledWork.fromJson(Map<String, Object?> json) => UnbilledWork(
    kind: readText(json['kind']) ?? '',
    id: readInt(json['id']) ?? 0,
    service: readText(json['service']) ?? '',
    priced: json['priced'] == true,
    date: readText(json['date']) ?? '',
    source: readText(json['source']) ?? '',
    cancelledInvoice: readText(json['cancelled_invoice']) ?? '',
    cancelReason: readText(json['cancel_reason']) ?? '',
  );

  /// consultation, laboratory or imaging.
  final String kind;
  final int id;
  final String service;
  final bool priced;
  final String date;
  final String source;
  final String cancelledInvoice;
  final String cancelReason;

  bool get fromCancelledBill => source == 'cancelled';

  /// Billed by "Bill priced work" (a cancelled bill's charge only when picked).
  bool get billableInBulk => priced && !fromCancelledBill;
}
