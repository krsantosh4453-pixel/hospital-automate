import 'package:hms_mobile/features/reports/data/reports_repository.dart';

// Synthetic data only. The Reports page bundle, and the periods asked for.
class FakeReportsRepository implements ReportsRepository {
  FakeReportsRepository({ReportBundle? bundle})
    : bundle =
          bundle ??
          (
            figures: null,
            doctors: const [],
            labTests: const [],
            prescriptions: 0,
            failed: false,
          );

  ReportBundle bundle;
  final List<ReportPeriod> periods = [];

  @override
  Future<ReportBundle> load(int hospitalId, ReportPeriod period) async {
    periods.add(period);
    return bundle;
  }
}
