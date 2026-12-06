import '../../../core/localization/l10n.dart';

// The built-in staff roles, copied from the web (assets/context/RoleContext.jsx
// DEFAULT_ROLES, pages/admin/Roles.jsx ROLE_DESCRIPTIONS and MATRIX,
// config/restrictableModules.js). Roles are part of the application; the
// server checks every request against them.

const _all = ['View', 'Add', 'Edit', 'Delete'];

/// The four actions a permission can grant.
const permissionActions = _all;

/// Every module of the app, in the web's order (ALL_MODULES).
const allModules = [
  'Dashboard',
  'Patients',
  'Appointments',
  'Queue',
  'Doctors',
  'Nurses',
  'Compounders',
  'Pharmacy',
  'Laboratory',
  'Billing',
  'Inventory',
  'Prescriptions',
  'Reports',
  'Emergency',
  'BloodBank',
  'IPD',
  'AIScribe',
  'Users',
  'Roles',
  'Hospitals',
  'Departments',
  'Permissions',
];

/// Modules the server can narrow per role (users/module_access.py).
const restrictableModules = {
  'Appointments',
  'AIScribe',
  'Billing',
  'BloodBank',
  'Compounders',
  'Doctors',
  'Emergency',
  'IPD',
  'Inventory',
  'Laboratory',
  'Nurses',
  'Patients',
  'Pharmacy',
  'Prescriptions',
  'Queue',
};

/// One built-in role: what it is for and what it may do per module.
class BuiltInRole {
  const BuiltInRole(this.name, this.description, this.permissions);

  final String name;
  final String Function(AppLocalizations) description;
  final Map<String, List<String>> permissions;

  bool get isAdmin => name == 'Admin';

  /// Whether the role may [action] in [module] before any hospital rule.
  bool grants(String module, String action) =>
      isAdmin || (permissions[module] ?? const []).contains(action);
}

/// Staff roles in the web's tab order (DEFAULT_ROLES without Patient).
final List<BuiltInRole> builtInStaffRoles = [
  BuiltInRole('Admin', (t) => t.permDescAdmin, {
    for (final m in allModules) m: _all,
    'Prescriptions': const ['View'],
  }),
  BuiltInRole('Doctor', (t) => t.permDescDoctor, const {
    'Dashboard': ['View'],
    'Patients': ['View', 'Edit'],
    'Appointments': ['View', 'Edit'],
    'Queue': ['View'],
    'Doctors': ['View'],
    'Prescriptions': ['View', 'Add', 'Edit'],
    'Laboratory': ['View', 'Add'],
    'Reports': ['View'],
    'IPD': ['View', 'Add', 'Edit'],
    'Emergency': ['View', 'Add', 'Edit'],
    'BloodBank': ['View', 'Add'],
    'AIScribe': ['View', 'Add', 'Edit'],
  }),
  BuiltInRole('Nurse', (t) => t.permDescNurse, const {
    'Dashboard': ['View'],
    'Patients': ['View', 'Edit'],
    'Appointments': ['View'],
    'Queue': ['View', 'Edit'],
    'Nurses': ['View', 'Edit'],
    'Prescriptions': ['View'],
    'IPD': ['View', 'Edit'],
    'Reports': ['View'],
    'Laboratory': ['View', 'Edit'],
    'Emergency': ['View', 'Add', 'Edit'],
    'BloodBank': ['View'],
  }),
  BuiltInRole('Compounder', (t) => t.permDescCompounder, const {
    'Dashboard': ['View'],
    'Compounders': ['View', 'Edit'],
    'Prescriptions': ['View'],
    'Pharmacy': ['View', 'Add', 'Edit'],
    'Inventory': ['View', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Receptionist', (t) => t.permDescReceptionist, const {
    'Dashboard': ['View'],
    'Patients': ['View', 'Add', 'Edit'],
    'Appointments': ['View', 'Add', 'Edit'],
    'Queue': ['View', 'Edit'],
    'Billing': ['View', 'Add'],
    'Doctors': ['View'],
    'Reports': ['View'],
  }),
  BuiltInRole('Pharmacist', (t) => t.permDescPharmacist, const {
    'Dashboard': ['View'],
    'Pharmacy': ['View', 'Add', 'Edit'],
    'Prescriptions': ['View', 'Edit'],
    'Compounders': ['View'],
    'Inventory': ['View', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Lab Staff', (t) => t.permDescLabStaff, const {
    'Dashboard': ['View'],
    'Laboratory': ['View', 'Add', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Radiology Staff', (t) => t.permDescRadiologyStaff, const {
    'Dashboard': ['View'],
    'Laboratory': ['View', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Blood Bank Staff', (t) => t.permDescBloodBankStaff, const {
    'Dashboard': ['View'],
    'BloodBank': ['View', 'Add', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Billing Staff', (t) => t.permDescBillingStaff, const {
    'Dashboard': ['View'],
    'Billing': ['View', 'Add', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Inventory Staff', (t) => t.permDescInventoryStaff, const {
    'Dashboard': ['View'],
    'Inventory': ['View', 'Add', 'Edit'],
    'Reports': ['View'],
  }),
  BuiltInRole('Hospital Manager', (t) => t.permDescHospitalManager, const {
    'Dashboard': ['View'],
    'Patients': ['View'],
    'Appointments': ['View', 'Add', 'Edit'],
    'Queue': ['View'],
    'Doctors': ['View', 'Add', 'Edit'],
    'Nurses': ['View', 'Add', 'Edit'],
    'Compounders': ['View'],
    'Pharmacy': ['View', 'Add', 'Edit'],
    'Laboratory': ['View'],
    'Billing': ['View', 'Add', 'Edit'],
    'Inventory': ['View', 'Add', 'Edit'],
    'Reports': ['View', 'Add', 'Edit'],
    'Emergency': ['View'],
    'BloodBank': ['View', 'Add', 'Edit'],
    'IPD': ['View'],
    'Users': ['View'],
    'Hospitals': ['View'],
    'Departments': ['View', 'Add', 'Edit'],
  }),
];

/// Roles page cards: role and what it is for (Roles.jsx ROLE_DESCRIPTIONS).
final List<(String, String Function(AppLocalizations))> roleCards = [
  ('Admin', (t) => t.roleDescAdmin),
  ('Hospital Manager', (t) => t.roleDescHospitalManager),
  ('Doctor', (t) => t.roleDescDoctor),
  ('Nurse', (t) => t.roleDescNurse),
  ('Receptionist', (t) => t.roleDescReceptionist),
  ('Pharmacist', (t) => t.roleDescPharmacist),
  ('Compounder', (t) => t.roleDescCompounder),
  ('Lab Staff', (t) => t.roleDescLabStaff),
  ('Radiology Staff', (t) => t.roleDescRadiologyStaff),
  ('Billing Staff', (t) => t.roleDescBillingStaff),
  ('Inventory Staff', (t) => t.roleDescInventoryStaff),
  ('Blood Bank Staff', (t) => t.roleDescBloodBankStaff),
];

/// Roles page access matrix: module -> role -> "R" or "RW" (Roles.jsx MATRIX).
const accessMatrix = <(String, Map<String, String>)>[
  (
    'Patients',
    {'Receptionist': 'RW', 'Doctor': 'RW', 'Nurse': 'RW', 'Admin': 'RW'},
  ),
  (
    'Appointments',
    {
      'Receptionist': 'RW',
      'Doctor': 'RW',
      'Admin': 'RW',
      'Hospital Manager': 'RW',
    },
  ),
  (
    'Visits & Queue',
    {
      'Receptionist': 'RW',
      'Doctor': 'RW',
      'Nurse': 'RW',
      'Admin': 'RW',
      'Hospital Manager': 'RW',
    },
  ),
  (
    'Vitals / Allergies / Orders',
    {'Doctor': 'RW', 'Nurse': 'RW', 'Admin': 'RW', 'Hospital Manager': 'RW'},
  ),
  (
    'Diagnoses / Clinical Notes',
    {'Doctor': 'RW', 'Admin': 'RW', 'Hospital Manager': 'RW'},
  ),
  (
    'Prescriptions',
    {
      'Doctor': 'RW',
      'Pharmacist': 'R',
      'Admin': 'RW',
      'Hospital Manager': 'RW',
    },
  ),
  ('AI Draft Approval', {'Doctor': 'RW'}),
  ('Laboratory Results', {'Lab Staff': 'RW', 'Doctor': 'R', 'Nurse': 'R'}),
  ('Sample Collection', {'Lab Staff': 'RW', 'Nurse': 'RW'}),
  ('Nursing / MAR', {'Nurse': 'RW', 'Doctor': 'RW', 'Admin': 'RW'}),
  ('IPD & Emergency', {'Doctor': 'RW', 'Nurse': 'RW', 'Admin': 'RW'}),
  ('Discharge Summary', {'Doctor': 'RW', 'Admin': 'RW'}),
  (
    'Pharmacy & Stock',
    {'Pharmacist': 'RW', 'Admin': 'RW', 'Hospital Manager': 'RW'},
  ),
  (
    'Billing & Payments',
    {
      'Billing Staff': 'RW',
      'Receptionist': 'RW',
      'Admin': 'RW',
      'Hospital Manager': 'RW',
    },
  ),
  (
    'Insurance Claims',
    {'Billing Staff': 'RW', 'Admin': 'RW', 'Hospital Manager': 'RW'},
  ),
  (
    'Procurement',
    {'Inventory Staff': 'RW', 'Admin': 'RW', 'Hospital Manager': 'RW'},
  ),
  (
    'Blood Bank',
    {
      'Blood Bank Staff': 'RW',
      'Lab Staff': 'RW',
      'Doctor': 'RW',
      'Nurse': 'RW',
      'Admin': 'RW',
      'Hospital Manager': 'RW',
    },
  ),
  ('Staff Administration', {'Admin': 'RW', 'Hospital Manager': 'RW'}),
  ('Audit Log', {'Admin': 'R'}),
];
