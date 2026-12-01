import 'package:hms_mobile/features/nursing/data/staff_roster.dart';

// Synthetic data only. The nurse and compounder lists in tests.
class FakeRosterRepository implements RosterRepository {
  FakeRosterRepository({
    this.nurseRows = const [],
    this.compounderRows = const [],
  });

  List<RosterMember> nurseRows;
  List<RosterMember> compounderRows;
  Object? addError;
  final List<({NurseDraft draft, int hospital})> added = [];

  @override
  Future<List<RosterMember>> members(RosterKind kind) async =>
      kind == RosterKind.nurses ? nurseRows : compounderRows;

  @override
  Future<RosterMember> addNurse(NurseDraft draft, int hospitalId) async {
    added.add((draft: draft, hospital: hospitalId));
    if (addError != null) throw addError!;
    final nurse = RosterMember(
      id: 70 + added.length,
      name: draft.name,
      phone: draft.phone,
      department: draft.department,
      shift: draft.shift,
      qualification: draft.qualification,
      status: draft.status,
    );
    nurseRows = [...nurseRows, nurse];
    return nurse;
  }
}
