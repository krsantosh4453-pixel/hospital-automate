/// The permissions the server grants each role, copied from
/// backend/users/role_permissions.py (ROLE_MODULE_ACTIONS), so widget tests
/// sign a role in with what it really holds.
library;

Set<String> _grant(Map<String, String> modules) => {
  for (final entry in modules.entries)
    for (final action in entry.value.split(','))
      '${entry.key}.${switch (action) {
        'V' => 'View',
        'A' => 'Add',
        'E' => 'Edit',
        'D' => 'Delete',
        _ => throw ArgumentError(action),
      }}',
};

const _allModules = [
  'Dashboard', 'Patients', 'Appointments', 'Queue', 'Doctors', 'Nurses', //
  'Compounders', 'Pharmacy', 'Laboratory', 'Billing', 'Inventory',
  'Prescriptions', 'Reports', 'Emergency', 'BloodBank', 'IPD', 'AIScribe',
  'Users', 'Roles', 'Hospitals', 'Departments', 'Permissions',
];

/// Admin: everything, but prescriptions read-only (decision 2, 2026-11-09).
final adminPermissions = _grant({
  for (final m in _allModules) m: 'V,A,E,D',
  'Prescriptions': 'V',
});

final hospitalManagerPermissions = _grant({
  'Dashboard': 'V',
  'Patients': 'V',
  'Appointments': 'V,A,E',
  'Queue': 'V',
  'Doctors': 'V,A,E',
  'Nurses': 'V,A,E',
  'Compounders': 'V',
  'Pharmacy': 'V,A,E',
  'Laboratory': 'V',
  'Billing': 'V,A,E',
  'Inventory': 'V,A,E',
  'Reports': 'V,A,E',
  'Emergency': 'V',
  'BloodBank': 'V,A,E',
  'IPD': 'V',
  'Users': 'V',
  'Hospitals': 'V',
  'Departments': 'V,A,E',
});

final receptionistPermissions = _grant({
  'Dashboard': 'V',
  'Patients': 'V,A,E',
  'Appointments': 'V,A,E',
  'Queue': 'V,E',
  'Billing': 'V,A',
  'Doctors': 'V',
  'Reports': 'V',
});

final nursePermissions = _grant({
  'Dashboard': 'V',
  'Patients': 'V,E',
  'Appointments': 'V',
  'Queue': 'V,E',
  'Nurses': 'V,E',
  'Prescriptions': 'V',
  'IPD': 'V,E',
  'Reports': 'V',
  'Laboratory': 'V,E',
  'Emergency': 'V,A,E',
  'BloodBank': 'V',
});

final pharmacistPermissions = _grant({
  'Dashboard': 'V',
  'Pharmacy': 'V,A,E',
  'Prescriptions': 'V,E',
  'Compounders': 'V',
  'Inventory': 'V,E',
  'Reports': 'V',
});
