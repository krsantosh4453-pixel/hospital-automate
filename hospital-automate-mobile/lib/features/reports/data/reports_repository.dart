import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/paged_rows.dart';
import '../../patient/data/json_read.dart';

/// The web's report periods and the server's names for them.
enum ReportPeriod {
  today('today'),
  week('last_7_days'),
  month('this_month'),
  year('this_year');

  const ReportPeriod(this.api);
  final String api;
}

/// The web shows the latest lab tests only.
const reportLabLimit = 10;

/// Figures from `reports/analytics/dashboard/`, counted on the server.
@immutable
class ReportFigures {
  const ReportFigures(this._json);

  final Map<String, Object?> _json;

  num _n(String section, String key) =>
      (asMap(_json[section])[key] as num?) ?? 0;

  int get patients => _n('patients', 'total').toInt();
  int? get doctors => readInt(asMap(_json['doctors'])['total']);
  int get appointments => _n('appointments', 'period_total').toInt();
  int get completed => _n('appointments', 'completed').toInt();
  int get confirmed => _n('appointments', 'scheduled').toInt();
  int get waiting => _n('queue', 'waiting').toInt();
  int get bills => _n('billing', 'period_invoices').toInt();
  int get paidBills => _n('billing', 'paid').toInt();
  int get pendingBills =>
      (_n('billing', 'unpaid') + _n('billing', 'partial')).toInt();

  /// The server blanks money figures (null) for roles that do not handle
  /// payments.
  bool get revenueHidden =>
      asMap(_json['billing']).containsKey('period_revenue') &&
      asMap(_json['billing'])['period_revenue'] == null;
  double get billingRevenue =>
      readMoney(asMap(_json['billing'])['period_revenue']) ?? 0;
  double get pharmacyRevenue =>
      readMoney(asMap(_json['pharmacy'])['period_revenue']) ?? 0;
  double get totalRevenue => billingRevenue + pharmacyRevenue;
  int get totalBeds => _n('ipd', 'total_beds').toInt();
  int get availableBeds => _n('ipd', 'available_beds').toInt();
  int get occupiedBeds => _n('ipd', 'occupied_beds').toInt();
}

typedef ReportDoctor = ({
  int id,
  String name,
  String department,
  String status,
});
typedef ReportLabTest = ({int id, String test, String patient, String status});

/// Everything the Reports page shows. Like the web (Promise.allSettled),
/// a part that fails is left empty and [failed] is set.
typedef ReportBundle = ({
  ReportFigures? figures,
  List<ReportDoctor> doctors,
  List<ReportLabTest> labTests,
  int prescriptions,
  bool failed,
});

abstract interface class ReportsRepository {
  Future<ReportBundle> load(int hospitalId, ReportPeriod period);
}

class ApiReportsRepository implements ReportsRepository {
  ApiReportsRepository(this._api);

  final ApiClient _api;

  @override
  Future<ReportBundle> load(int hospitalId, ReportPeriod period) async {
    var failed = false;
    Future<T> settle<T>(Future<T> call, T fallback) async {
      try {
        return await call;
      } on Object {
        failed = true;
        return fallback;
      }
    }

    final hospital = {'hospital': hospitalId};
    final (figures, doctors, labs, prescriptions) = await (
      settle<ReportFigures?>(
        _api.get(
          'reports/analytics/dashboard/',
          query: {...hospital, 'period': period.api},
          decode: (json) => ReportFigures(asMap(json)),
        ),
        null,
      ),
      settle(getAllRows(_api, 'doctors/', query: hospital), const []),
      settle(
        getAllRows(_api, 'laboratory/', query: hospital, maxPages: 1),
        const [],
      ),
      settle(
        _api.get(
          'clinical/prescriptions/',
          query: hospital,
          decode: (json) => json is Map
              ? readInt(json['count']) ?? readRows(json).length
              : readRows(json).length,
        ),
        0,
      ),
    ).wait;
    return (
      figures: figures,
      doctors: [
        for (final d in doctors)
          (
            id: readInt(d['id']) ?? 0,
            name: readText(d['name']) ?? '',
            department: readText(d['specialization']) ?? '',
            status: readText(d['status']) ?? '',
          ),
      ],
      labTests: [
        for (final t in labs.take(reportLabLimit))
          (
            id: readInt(t['id']) ?? 0,
            test: readText(t['name']) ?? '',
            patient: readText(t['patient_name']) ?? '',
            status: readText(t['status']) ?? '',
          ),
      ],
      prescriptions: prescriptions,
      failed: failed,
    );
  }
}
