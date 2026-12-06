import 'package:flutter/foundation.dart';

import '../../../core/localization/l10n.dart';
import '../data/hospital_services_repository.dart';

/// The tabs of the Hospital services page, ported from the web's
/// serviceConfigs.js. Roles mirror hospital_services/views.py; the server
/// enforces them, these only decide what is shown.

typedef Label = String Function(AppLocalizations t);

enum FieldKind {
  text,
  number,
  date,
  dateTime,
  textarea,
  checkbox,
  choice,
  source,
}

/// Where a [FieldKind.source] field takes its choices from.
enum SourceKind { patients, departments, doctors, service }

@immutable
class FieldSpec {
  const FieldSpec(
    this.name,
    this.label, {
    this.kind = FieldKind.text,
    this.required = false,
    this.options = const [],
    this.source,
    this.resource,
    this.optionLabel,
    this.filter,
    this.placeholder,
  });

  final String name;
  final Label label;
  final FieldKind kind;
  final bool required;

  /// [FieldKind.choice] values, sent as written (shown translated).
  final List<String> options;
  final SourceKind? source;

  /// The service resource of a [SourceKind.service] field.
  final String? resource;
  final String Function(ServiceRow row)? optionLabel;
  final bool Function(ServiceRow row)? filter;
  final Label? placeholder;
}

enum ColumnKind { text, dateTime, status, truncated }

@immutable
class ColumnSpec {
  const ColumnSpec(this.key, this.label, [this.kind = ColumnKind.text]);

  final String key;
  final Label label;
  final ColumnKind kind;
}

@immutable
class ActionSpec {
  const ActionSpec(
    this.verb,
    this.label, {
    required this.statuses,
    this.fields = const [],
    this.roles,
  });

  final String verb;
  final Label label;

  /// Row statuses the action applies to.
  final Set<String> statuses;
  final List<FieldSpec> fields;

  /// Null: every role of the tab.
  final Set<String>? roles;
}

@immutable
class PanelSpec {
  const PanelSpec({
    required this.resource,
    required this.description,
    required this.createLabel,
    required this.columns,
    this.fields = const [],
    this.actions = const [],
    this.createRoles,
  });

  final String resource;
  final Label description;
  final Label createLabel;
  final List<ColumnSpec> columns;
  final List<FieldSpec> fields;
  final List<ActionSpec> actions;
  final Set<String>? createRoles;
}

@immutable
class TabSpec {
  const TabSpec(this.id, this.label, {required this.panels, this.roles});

  final String id;
  final Label label;
  final List<PanelSpec> panels;

  /// Null: everyone.
  final Set<String>? roles;
}

const _managers = {'Admin', 'Hospital Manager'};

/// The web shows a patient as "Name · P001".
String patientOptionLabel(ServiceRow p) =>
    '${p['name'] ?? ''} · P${'${p['id'] ?? ''}'.padLeft(3, '0')}';

FieldSpec _patient({bool required = true}) => FieldSpec(
  'patient',
  (t) => t.svPatient,
  kind: FieldKind.source,
  source: SourceKind.patients,
  required: required,
);

FieldSpec _department(String name, Label label) => FieldSpec(
  name,
  label,
  kind: FieldKind.source,
  source: SourceKind.departments,
  required: true,
);

final _reason = [FieldSpec('reason', (t) => t.svReason, required: true)];

/// The web's SERVICE_TABS, in order.
final serviceTabs = <TabSpec>[
  TabSpec(
    'ot',
    (t) => t.svTabOt,
    roles: {..._managers, 'Doctor', 'Nurse'},
    panels: [
      PanelSpec(
        resource: 'ot-bookings',
        description: (t) => t.svOtIntro,
        createLabel: (t) => t.svBookTheatre,
        createRoles: {..._managers, 'Doctor'},
        columns: [
          ColumnSpec('scheduled_start', (t) => t.svStarts, ColumnKind.dateTime),
          ColumnSpec('theatre_name', (t) => t.svTheatre),
          ColumnSpec('patient_name', (t) => t.svPatient),
          ColumnSpec('procedure_name', (t) => t.svProcedure),
          ColumnSpec('surgeon_name', (t) => t.svSurgeon),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
        ],
        fields: [
          FieldSpec(
            'theatre',
            (t) => t.svTheatre,
            kind: FieldKind.source,
            source: SourceKind.service,
            resource: 'theatres',
            required: true,
            optionLabel: (o) => '${o['name'] ?? ''}',
            filter: (o) => o['is_active'] == true,
          ),
          FieldSpec(
            'surgeon',
            (t) => t.svSurgeon,
            kind: FieldKind.source,
            source: SourceKind.doctors,
            required: true,
          ),
          _patient(),
          FieldSpec('procedure_name', (t) => t.svProcedure, required: true),
          FieldSpec(
            'scheduled_start',
            (t) => t.svStarts,
            kind: FieldKind.dateTime,
            required: true,
          ),
          FieldSpec(
            'scheduled_end',
            (t) => t.svEnds,
            kind: FieldKind.dateTime,
            required: true,
          ),
          FieldSpec(
            'anaesthesia',
            (t) => t.svAnaesthesia,
            kind: FieldKind.choice,
            options: const [
              'General',
              'Spinal',
              'Regional',
              'Local',
              'Sedation',
            ],
          ),
          FieldSpec('notes', (t) => t.svNotes, kind: FieldKind.textarea),
        ],
        actions: [
          ActionSpec('start', (t) => t.svStart, statuses: {'Scheduled'}),
          ActionSpec(
            'complete',
            (t) => t.svComplete,
            statuses: {'In progress'},
          ),
          ActionSpec(
            'cancel',
            (t) => t.svCancel,
            statuses: {'Scheduled'},
            fields: _reason,
            roles: {..._managers, 'Doctor'},
          ),
        ],
      ),
      PanelSpec(
        resource: 'theatres',
        description: (t) => t.svTheatresIntro,
        createLabel: (t) => t.svAddTheatre,
        createRoles: _managers,
        columns: [
          ColumnSpec('name', (t) => t.svTheatre),
          ColumnSpec('is_active', (t) => t.svInUse),
        ],
        fields: [FieldSpec('name', (t) => t.svName, required: true)],
      ),
    ],
  ),
  TabSpec(
    'ambulance',
    (t) => t.svTabAmbulance,
    roles: {..._managers, 'Receptionist', 'Nurse'},
    panels: [
      PanelSpec(
        resource: 'ambulance-trips',
        description: (t) => t.svTripsIntro,
        createLabel: (t) => t.svNewCall,
        columns: [
          ColumnSpec('requested_at', (t) => t.svCalled, ColumnKind.dateTime),
          ColumnSpec('caller_name', (t) => t.svCaller),
          ColumnSpec('pickup', (t) => t.svPickup),
          ColumnSpec('destination', (t) => t.svDestination),
          ColumnSpec('vehicle_number', (t) => t.svTabAmbulance),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
        ],
        fields: [
          FieldSpec('caller_name', (t) => t.svCallerName, required: true),
          FieldSpec('caller_phone', (t) => t.svCallerPhone, required: true),
          FieldSpec('pickup', (t) => t.svPickupAddress, required: true),
          FieldSpec('destination', (t) => t.svDestination, required: true),
          _patient(required: false),
        ],
        actions: [
          ActionSpec(
            'dispatch_trip',
            (t) => t.svDispatch,
            statuses: {'Requested'},
            fields: [
              FieldSpec(
                'ambulance',
                (t) => t.svTabAmbulance,
                kind: FieldKind.source,
                source: SourceKind.service,
                resource: 'ambulances',
                required: true,
                optionLabel: (a) => '${a['vehicle_number']} · ${a['kind']}',
                filter: (a) => a['status'] == 'Available',
              ),
              FieldSpec('crew', (t) => t.svCrew),
            ],
          ),
          ActionSpec('complete', (t) => t.svComplete, statuses: {'Dispatched'}),
          ActionSpec(
            'cancel',
            (t) => t.svCancel,
            statuses: {'Requested', 'Dispatched'},
          ),
        ],
      ),
      PanelSpec(
        resource: 'ambulances',
        description: (t) => t.svAmbulancesIntro,
        createLabel: (t) => t.svAddAmbulance,
        createRoles: _managers,
        columns: [
          ColumnSpec('vehicle_number', (t) => t.svVehicle),
          ColumnSpec('kind', (t) => t.svType),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
        ],
        fields: [
          FieldSpec('vehicle_number', (t) => t.svVehicleNumber, required: true),
          FieldSpec(
            'kind',
            (t) => t.svType,
            kind: FieldKind.choice,
            options: const ['BLS', 'ALS'],
            required: true,
          ),
        ],
      ),
    ],
  ),
  TabSpec(
    'mortuary',
    (t) => t.svTabMortuary,
    roles: {..._managers, 'Doctor', 'Nurse'},
    panels: [
      PanelSpec(
        resource: 'mortuary',
        description: (t) => t.svMortuaryIntro,
        createLabel: (t) => t.svReceiveBody,
        columns: [
          ColumnSpec('deceased_name', (t) => t.svName),
          ColumnSpec(
            'time_of_death',
            (t) => t.svTimeOfDeath,
            ColumnKind.dateTime,
          ),
          ColumnSpec('storage_unit', (t) => t.svUnit),
          ColumnSpec('police_case', (t) => t.svPoliceCase),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
          ColumnSpec('released_to_name', (t) => t.svReleasedTo),
        ],
        fields: [
          _patient(required: false),
          FieldSpec('deceased_name', (t) => t.svDeceasedName, required: true),
          FieldSpec(
            'time_of_death',
            (t) => t.svTimeOfDeath,
            kind: FieldKind.dateTime,
            required: true,
          ),
          FieldSpec('storage_unit', (t) => t.svStorageUnit, required: true),
          FieldSpec('certified_cause', (t) => t.svCause),
          FieldSpec(
            'police_case',
            (t) => t.svMedicoLegal,
            kind: FieldKind.checkbox,
          ),
          FieldSpec('police_reference', (t) => t.svPoliceReference),
        ],
        actions: [
          ActionSpec(
            'release',
            (t) => t.svRelease,
            statuses: {'In custody'},
            roles: {..._managers, 'Doctor'},
            fields: [
              FieldSpec(
                'released_to_name',
                (t) => t.svReleasedTo,
                required: true,
              ),
              FieldSpec(
                'released_to_relation',
                (t) => t.svRelation,
                required: true,
              ),
              FieldSpec(
                'released_to_id_last4',
                (t) => t.svIdLast4,
                required: true,
              ),
              FieldSpec('police_reference', (t) => t.svPoliceClearance),
            ],
          ),
        ],
      ),
    ],
  ),
  TabSpec(
    'cssd',
    (t) => t.svTabCssd,
    roles: {..._managers, 'Nurse', 'Inventory Staff'},
    panels: [
      PanelSpec(
        resource: 'sterilization-cycles',
        description: (t) => t.svCyclesIntro,
        createLabel: (t) => t.svRecordCycle,
        columns: [
          ColumnSpec('set_code', (t) => t.svSet),
          ColumnSpec('set_name', (t) => t.svName),
          ColumnSpec('method', (t) => t.svMethod),
          ColumnSpec('load_number', (t) => t.svLoad),
          ColumnSpec(
            'expires_at',
            (t) => t.svSterileUntil,
            ColumnKind.dateTime,
          ),
          ColumnSpec('indicator_passed', (t) => t.svIndicatorPassed),
          ColumnSpec('issued_to_name', (t) => t.svIssuedTo),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
        ],
        fields: [
          FieldSpec(
            'sterile_set',
            (t) => t.svSet,
            kind: FieldKind.source,
            source: SourceKind.service,
            resource: 'sterile-sets',
            required: true,
            optionLabel: (s) => '${s['code']} · ${s['name']}',
          ),
          FieldSpec(
            'method',
            (t) => t.svMethod,
            kind: FieldKind.choice,
            options: const ['Autoclave', 'ETO', 'Plasma'],
            required: true,
          ),
          FieldSpec('load_number', (t) => t.svLoadNumber, required: true),
          FieldSpec(
            'sterilized_at',
            (t) => t.svSterilizedAt,
            kind: FieldKind.dateTime,
            required: true,
          ),
          FieldSpec(
            'expires_at',
            (t) => t.svSterileUntil,
            kind: FieldKind.dateTime,
            required: true,
          ),
          FieldSpec(
            'indicator_passed',
            (t) => t.svIndicatorPassed,
            kind: FieldKind.checkbox,
          ),
        ],
        actions: [
          ActionSpec(
            'issue',
            (t) => t.svIssue,
            statuses: {'Sterile'},
            fields: [_department('issued_to', (t) => t.svIssueTo)],
          ),
          ActionSpec('return', (t) => t.svReturned, statuses: {'Issued'}),
        ],
      ),
      PanelSpec(
        resource: 'sterile-sets',
        description: (t) => t.svSetsIntro,
        createLabel: (t) => t.svAddSet,
        columns: [
          ColumnSpec('code', (t) => t.svCode),
          ColumnSpec('name', (t) => t.svName),
        ],
        fields: [
          FieldSpec('code', (t) => t.svCode, required: true),
          FieldSpec('name', (t) => t.svName, required: true),
        ],
      ),
    ],
  ),
  TabSpec(
    'laundry',
    (t) => t.svTabLaundry,
    roles: {..._managers, 'Nurse', 'Inventory Staff'},
    panels: [
      PanelSpec(
        resource: 'laundry',
        description: (t) => t.svLaundryIntro,
        createLabel: (t) => t.svSendLinen,
        columns: [
          ColumnSpec('sent_at', (t) => t.svSent, ColumnKind.dateTime),
          ColumnSpec('department_name', (t) => t.svDepartment),
          ColumnSpec('item_type', (t) => t.svItem),
          ColumnSpec('quantity_sent', (t) => t.svSent),
          ColumnSpec('quantity_returned', (t) => t.svReturned),
          ColumnSpec('shortfall', (t) => t.svShort),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
        ],
        fields: [
          _department('department', (t) => t.svDepartment),
          FieldSpec(
            'item_type',
            (t) => t.svItem,
            required: true,
            placeholder: (t) => t.svItemHint,
          ),
          FieldSpec(
            'quantity_sent',
            (t) => t.svQuantity,
            kind: FieldKind.number,
            required: true,
          ),
        ],
        actions: [
          ActionSpec(
            'returned',
            (t) => t.svReceivedBack,
            statuses: {'Sent'},
            fields: [
              FieldSpec(
                'quantity_returned',
                (t) => t.svQuantityBack,
                kind: FieldKind.number,
                required: true,
              ),
              FieldSpec('note', (t) => t.svNote),
            ],
          ),
        ],
      ),
    ],
  ),
  TabSpec(
    'leave',
    (t) => t.svTabLeave,
    panels: [
      PanelSpec(
        resource: 'leave',
        description: (t) => t.svLeaveIntro,
        createLabel: (t) => t.svApplyLeave,
        columns: [
          ColumnSpec('staff_name', (t) => t.svStaff),
          ColumnSpec('kind', (t) => t.svType),
          ColumnSpec('start_date', (t) => t.svFrom),
          ColumnSpec('end_date', (t) => t.svTo),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
          ColumnSpec('decision_note', (t) => t.svNote),
        ],
        fields: [
          FieldSpec(
            'kind',
            (t) => t.svType,
            kind: FieldKind.choice,
            options: const ['Casual', 'Sick', 'Earned', 'Other'],
            required: true,
          ),
          FieldSpec(
            'start_date',
            (t) => t.svFrom,
            kind: FieldKind.date,
            required: true,
          ),
          FieldSpec(
            'end_date',
            (t) => t.svTo,
            kind: FieldKind.date,
            required: true,
          ),
          FieldSpec('reason', (t) => t.svReason),
        ],
        actions: [
          ActionSpec(
            'approve',
            (t) => t.svApprove,
            statuses: {'Pending'},
            roles: _managers,
          ),
          ActionSpec(
            'reject',
            (t) => t.svReject,
            statuses: {'Pending'},
            roles: _managers,
            fields: [FieldSpec('note', (t) => t.svReason, required: true)],
          ),
        ],
      ),
    ],
  ),
  TabSpec(
    'feedback',
    (t) => t.svTabFeedback,
    roles: {..._managers, 'Receptionist', 'Nurse', 'Doctor'},
    panels: [
      PanelSpec(
        resource: 'feedback',
        description: (t) => t.svFeedbackIntro,
        createLabel: (t) => t.svRecordFeedback,
        columns: [
          ColumnSpec('created_at', (t) => t.svWhen, ColumnKind.dateTime),
          ColumnSpec('patient_name', (t) => t.svPatient),
          ColumnSpec('rating', (t) => t.svRating),
          ColumnSpec('category', (t) => t.svAbout),
          ColumnSpec('comments', (t) => t.svComments),
          ColumnSpec('status', (t) => t.status, ColumnKind.status),
          ColumnSpec('response', (t) => t.svResponse),
        ],
        fields: [
          _patient(required: false),
          FieldSpec(
            'rating',
            (t) => t.svRatingField,
            kind: FieldKind.number,
            required: true,
          ),
          FieldSpec(
            'category',
            (t) => t.svAbout,
            kind: FieldKind.choice,
            options: const [
              'Care',
              'Cleanliness',
              'Waiting time',
              'Staff behaviour',
              'Billing',
              'Other',
            ],
            required: true,
          ),
          FieldSpec('comments', (t) => t.svComments, kind: FieldKind.textarea),
        ],
        actions: [
          ActionSpec(
            'respond',
            (t) => t.svRespond,
            statuses: {'New', 'Reviewed'},
            roles: _managers,
            fields: [
              FieldSpec(
                'response',
                (t) => t.svResponseField,
                kind: FieldKind.textarea,
                required: true,
              ),
              FieldSpec('close', (t) => t.svCloseIt, kind: FieldKind.checkbox),
            ],
          ),
        ],
      ),
    ],
  ),
  TabSpec(
    'templates',
    (t) => t.svTabTemplates,
    roles: {..._managers, 'Doctor', 'Nurse'},
    panels: [
      PanelSpec(
        resource: 'templates',
        description: (t) => t.svTemplatesIntro('{placeholders}'),
        createLabel: (t) => t.svNewTemplate,
        createRoles: {..._managers, 'Doctor'},
        columns: [
          ColumnSpec('name', (t) => t.svName),
          ColumnSpec('kind', (t) => t.svKind),
          ColumnSpec('body', (t) => t.svText, ColumnKind.truncated),
        ],
        fields: [
          FieldSpec('name', (t) => t.svName, required: true),
          FieldSpec(
            'kind',
            (t) => t.svKind,
            kind: FieldKind.choice,
            options: const [
              'Clinical note',
              'Discharge advice',
              'Letter',
              'Message',
            ],
            required: true,
          ),
          FieldSpec(
            'body',
            (t) => t.svText,
            kind: FieldKind.textarea,
            required: true,
          ),
        ],
      ),
    ],
  ),
];

/// A choice or row value as the web shows it (t(option)).
String serviceValueLabel(AppLocalizations t, String value) => switch (value) {
  'General' => t.svOptGeneral,
  'Spinal' => t.svOptSpinal,
  'Regional' => t.svOptRegional,
  'Local' => t.svOptLocal,
  'Sedation' => t.svOptSedation,
  'Autoclave' => t.svOptAutoclave,
  'Plasma' => t.svOptPlasma,
  'Casual' => t.svOptCasual,
  'Sick' => t.svOptSick,
  'Earned' => t.svOptEarned,
  'Other' => t.svOptOther,
  'Care' => t.svOptCare,
  'Cleanliness' => t.svOptCleanliness,
  'Waiting time' => t.svOptWaiting,
  'Staff behaviour' => t.svOptStaff,
  'Billing' => t.svOptBilling,
  'Clinical note' => t.svOptClinicalNote,
  'Discharge advice' => t.svOptDischarge,
  'Letter' => t.svOptLetter,
  'Message' => t.svOptMessage,
  _ => value,
};
