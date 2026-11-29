import 'package:flutter/foundation.dart';

import '../../patient/data/json_read.dart';

/// One row of `audit/audit-logs/`: who did what to which record, and when.
@immutable
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    this.userId,
    this.username,
    this.modelName,
    this.objectId,
    this.createdAt,
    this.ipAddress,
    this.details,
  });

  factory AuditEntry.fromJson(Map<String, Object?> json) => AuditEntry(
    id: readInt(json['id']) ?? 0,
    action: readText(json['action']) ?? '',
    userId: readInt(json['user']),
    username: readText(json['username']),
    modelName: readText(json['model_name']),
    objectId: readText(json['object_id']),
    createdAt: readDateTime(json['created_at']),
    ipAddress: readText(json['ip_address']),
    details: readText(json['details']),
  );

  final String? ipAddress;

  /// JSON text (changes, reason, values before) or a plain sentence.
  final String? details;

  final int id;

  /// Dotted action name, for example `patients.patient.create`.
  final String action;
  final int? userId;
  final String? username;
  final String? modelName;
  final String? objectId;
  final DateTime? createdAt;
}

/// One attempt to send a notification (`notifications/deliveries/`). A
/// "skipped" row says why (no consent, provider not set up).
@immutable
class MessageDelivery {
  const MessageDelivery({
    required this.id,
    required this.patientName,
    required this.channel,
    required this.status,
    this.error,
    this.attemptedAt,
  });

  factory MessageDelivery.fromJson(Map<String, Object?> json) =>
      MessageDelivery(
        id: readInt(json['id']) ?? 0,
        patientName: readText(json['patient_name']) ?? '',
        channel: readText(json['channel']) ?? '',
        status: readText(json['status']) ?? '',
        error: readText(json['error']),
        attemptedAt: readDateTime(json['attempted_at']),
      );

  final int id;
  final String patientName;
  final String channel;
  final String status;
  final String? error;
  final DateTime? attemptedAt;
}

/// An automated call queued after a text message failed
/// (`notifications/voice-calls/`).
@immutable
class VoiceCall {
  const VoiceCall({
    required this.id,
    required this.patientName,
    required this.reason,
    required this.status,
    this.error,
    this.createdAt,
  });

  factory VoiceCall.fromJson(Map<String, Object?> json) => VoiceCall(
    id: readInt(json['id']) ?? 0,
    patientName: readText(json['patient_name']) ?? '',
    reason: readText(json['reason']) ?? readText(json['event']) ?? '',
    status: readText(json['status']) ?? '',
    error: readText(json['error']),
    createdAt: readDateTime(json['created_at']),
  );

  final int id;
  final String patientName;

  /// Why the call was made (the web shows `reason || event`).
  final String reason;
  final String status;
  final String? error;
  final DateTime? createdAt;
}

/// An open patient data request or complaint (DPDP Act), answered by the
/// hospital's Admin or Manager by [dueAt].
@immutable
class RightsRequest {
  const RightsRequest({
    required this.id,
    required this.patientName,
    required this.kindLabel,
    this.details,
    this.dueAt,
    this.overdue = false,
  });

  factory RightsRequest.fromJson(Map<String, Object?> json) => RightsRequest(
    id: readInt(json['id']) ?? 0,
    patientName: readText(json['patient_name']) ?? '',
    kindLabel: readText(json['kind_label']) ?? '',
    details: readText(json['details']),
    dueAt: readDateTime(json['due_at']),
    overdue: json['overdue'] == true,
  );

  final int id;
  final String patientName;
  final String kindLabel;
  final String? details;
  final DateTime? dueAt;
  final bool overdue;
}

/// The outcomes the web offers when answering a data request.
enum RightsOutcome {
  inProgress('in_progress'),
  completed('completed'),
  refused('refused');

  const RightsOutcome(this.wire);

  /// The value the server expects in `status`.
  final String wire;
}

/// One hospital's narrowing of a built-in role for one module
/// (`hospital/role-restrictions/`): [access] is `view` (view only) or
/// `none` (no access). No row means the role keeps its built-in access.
@immutable
class RoleRestriction {
  const RoleRestriction({
    required this.id,
    required this.role,
    required this.module,
    required this.access,
  });

  factory RoleRestriction.fromJson(Map<String, Object?> json) =>
      RoleRestriction(
        id: readInt(json['id']) ?? 0,
        role: readText(json['role']) ?? '',
        module: readText(json['module']) ?? '',
        access: readText(json['access']) ?? '',
      );

  final int id;
  final String role;
  final String module;
  final String access;
}

/// One ward duty of the roster (`nurses/ward-assignments/`).
@immutable
class WardDuty {
  const WardDuty({
    required this.id,
    required this.nurseName,
    required this.wardName,
    required this.shift,
    required this.isActive,
  });

  factory WardDuty.fromJson(Map<String, Object?> json) => WardDuty(
    id: readInt(json['id']) ?? 0,
    nurseName: readText(json['nurse_name']) ?? '',
    wardName: readText(json['ward_name']) ?? '',
    shift: readText(json['shift']) ?? '',
    isActive: json['is_active'] != false,
  );

  final int id;
  final String nurseName;
  final String wardName;

  /// Morning, Evening or Night.
  final String shift;

  /// False once cancelled (the record is kept).
  final bool isActive;
}

/// A nurse of the hospital (`nurses/nurses/`), for the duty form.
@immutable
class NurseOption {
  const NurseOption({
    required this.id,
    required this.name,
    required this.linked,
  });

  factory NurseOption.fromJson(Map<String, Object?> json) => NurseOption(
    id: readInt(json['id']) ?? 0,
    name: readText(json['name']) ?? '',
    linked: json['user'] != null,
  );

  final int id;
  final String name;

  /// Linked to a staff login; unlinked nurses see no ward patients yet.
  final bool linked;
}

/// The Audit log page's filters (`audit/audit-logs/` query). Blank means
/// "any"; [from] and [to] are YYYY-MM-DD.
@immutable
class AuditFilter {
  const AuditFilter({
    this.action = '',
    this.model = '',
    this.user = '',
    this.from = '',
    this.to = '',
  });

  /// Removals are recorded as `entered_in_error` (the web's Removed records).
  static const removed = AuditFilter(action: 'entered_in_error');

  final String action;
  final String model;
  final String user;
  final String from;
  final String to;

  bool get isEmpty => [action, model, user, from, to].every((v) => v.isEmpty);

  Map<String, Object?> toQuery() => {
    for (final (key, value) in [
      ('action', action),
      ('model', model),
      ('user', user),
      ('from', from),
      ('to', to),
    ])
      if (value.trim().isNotEmpty) key: value.trim(),
  };
}

/// One page of the audit trail and the total it belongs to.
@immutable
class AuditPage {
  const AuditPage({required this.rows, required this.count});

  final List<AuditEntry> rows;
  final int count;
}

/// `hospital/security-overview/`: the acting hospital's security picture,
/// read only, for its Admin (SecuritySettings.jsx HospitalOverview).
@immutable
class SecurityOverview {
  const SecurityOverview({
    required this.alerts,
    required this.sessions,
    required this.signIns,
    required this.staff,
    required this.requireVerifiedDoctors,
    required this.unverifiedDoctors,
  });

  factory SecurityOverview.fromJson(Object? json) {
    final map = asMap(json);
    final settings = asMap(map['settings']);
    return SecurityOverview(
      alerts: [
        for (final r in readRows(map['alerts']))
          (
            detail: readText(r['detail']) ?? '',
            name: readText(r['name']) ?? '',
            at: readDateTime(r['at']),
          ),
      ],
      sessions: [
        for (final r in readRows(map['sessions']))
          (
            name: readText(r['name']) ?? '',
            device: [
              ?readText(r['platform']),
              ?readText(r['app_version']),
            ].join(' '),
            signedIn: readDateTime(r['created_at']),
            lastUsed: readDateTime(r['last_used_at']),
          ),
      ],
      signIns: [
        for (final r in readRows(map['sign_in_history']))
          (
            name: readText(r['name']) ?? '',
            action: readText(r['action']) ?? '',
            at: readDateTime(r['at']),
          ),
      ],
      staff: [
        for (final r in readRows(map['staff']))
          (
            name: readText(r['name']) ?? '',
            role: readText(r['role']) ?? '',
            active: r['is_active'] == true,
            permissions: [
              for (final p
                  in (r['permissions'] is List
                      ? r['permissions'] as List
                      : const []))
                '$p',
            ],
          ),
      ],
      requireVerifiedDoctors: settings['require_verified_doctors'] == true,
      unverifiedDoctors: readInt(settings['unverified_doctors']) ?? 0,
    );
  }

  final List<({String detail, String name, DateTime? at})> alerts;
  final List<
    ({String name, String device, DateTime? signedIn, DateTime? lastUsed})
  >
  sessions;
  final List<({String name, String action, DateTime? at})> signIns;
  final List<
    ({String name, String role, bool active, List<String> permissions})
  >
  staff;
  final bool requireVerifiedDoctors;
  final int unverifiedDoctors;
}

/// `auth/security-settings/`: the server-wide configuration, platform staff
/// only (SecuritySettings.jsx ServerSettings).
@immutable
class ServerSecurity {
  const ServerSecurity({required this.settings, required this.howToChange});

  factory ServerSecurity.fromJson(Object? json) {
    final map = asMap(json);
    return ServerSecurity(
      howToChange: readText(map['how_to_change']) ?? '',
      settings: [
        for (final r in readRows(map['settings']))
          (
            key: readText(r['key']) ?? '',
            label: readText(r['label']) ?? '',
            value: r['value'],
            secure: r['secure'] is bool ? r['secure'] as bool : null,
            note: readText(r['note']),
          ),
      ],
    );
  }

  final List<
    ({String key, String label, Object? value, bool? secure, String? note})
  >
  settings;
  final String howToChange;
}

/// One emergency (break-glass) access grant (`audit/break-glass/`).
@immutable
class BreakGlassGrant {
  const BreakGlassGrant({
    required this.id,
    required this.username,
    required this.patientName,
    required this.patientId,
    required this.reason,
    required this.isActive,
    this.patientUhid,
    this.createdAt,
    this.expiresAt,
    this.endedAt,
    this.reviewedAt,
    this.reviewedBy,
    this.reviewNote,
  });

  factory BreakGlassGrant.fromJson(Map<String, Object?> json) =>
      BreakGlassGrant(
        id: readInt(json['id']) ?? 0,
        username: readText(json['username']) ?? '',
        patientName: readText(json['patient_name']) ?? '',
        patientId: readInt(json['patient']) ?? 0,
        patientUhid: readText(json['patient_uhid']),
        reason: readText(json['reason']) ?? '',
        isActive: json['is_active'] == true,
        createdAt: readDateTime(json['created_at']),
        expiresAt: readDateTime(json['expires_at']),
        endedAt: readDateTime(json['ended_at']),
        reviewedAt: readDateTime(json['reviewed_at']),
        reviewedBy: readText(json['reviewed_by_username']),
        reviewNote: readText(json['review_note']),
      );

  final int id;
  final String username;
  final String patientName;
  final int patientId;
  final String? patientUhid;
  final String reason;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final DateTime? endedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final String? reviewNote;

  /// The UHID, else the record number as the web writes it (P012).
  String get patientLabel =>
      patientUhid ?? 'P${patientId.toString().padLeft(3, '0')}';
}
