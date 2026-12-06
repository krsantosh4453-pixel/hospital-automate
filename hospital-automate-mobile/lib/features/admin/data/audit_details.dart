import 'dart:convert';

// One audit row's details made readable, ported from the web's
// components/AuditDetails.jsx: an edit shows each field's old and new value,
// a removal its reason and the values the record had before.

/// The parts of an audit row's details.
class AuditDetails {
  const AuditDetails({
    this.reason,
    this.changes = const [],
    this.before = const [],
    this.text,
  });

  final String? reason;

  /// (field, old value, new value) for each changed field.
  final List<(String, String, String)> changes;

  /// (field, value) the record had before it was removed.
  final List<(String, String)> before;

  /// A plain sentence, or the remaining keys as JSON.
  final String? text;
}

String _show(Object? value) => value == null || value == '' ? '—' : '$value';

/// Reads [details] as the web does; null when there is nothing to show.
AuditDetails? readAuditDetails(String? details) {
  if (details == null || details.isEmpty) return null;
  Object? parsed;
  try {
    parsed = jsonDecode(details);
  } on FormatException {
    return AuditDetails(text: details);
  }
  if (parsed is! Map) return AuditDetails(text: '$parsed');
  final rest = Map<String, Object?>.from(parsed)
    ..remove('changes')
    ..remove('reason')
    ..remove('before')
    ..remove('text');
  final changes = parsed['changes'];
  final before = parsed['before'];
  final reason = parsed['reason'];
  final text = parsed['text'];
  return AuditDetails(
    reason: reason == null ? null : '$reason',
    changes: [
      if (changes is Map)
        for (final MapEntry(:key, :value) in changes.entries)
          (
            '$key',
            _show(value is Map ? value['from'] : null),
            _show(value is Map ? value['to'] : null),
          ),
    ],
    before: [
      if (before is Map)
        for (final MapEntry(:key, :value) in before.entries)
          ('$key', _show(value)),
    ],
    text: text != null
        ? '$text'
        : rest.isEmpty
        ? null
        : jsonEncode(rest),
  );
}
