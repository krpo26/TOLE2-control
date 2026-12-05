/// Registro de quién hizo qué y cuándo (altas, cambios y bajas).
class AuditLog {
  final String id;
  final DateTime date;
  final String username;
  final String action;
  final String entityType;
  final String entityLabel;

  AuditLog({
    required this.id,
    required this.date,
    required this.username,
    required this.action,
    required this.entityType,
    required this.entityLabel,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'date': date.toIso8601String(),
        'username': username,
        'action': action,
        'entity_type': entityType,
        'entity_label': entityLabel,
      };

  factory AuditLog.fromMap(Map<String, dynamic> map) => AuditLog(
        id: map['id'] as String,
        date: DateTime.parse(map['date'] as String),
        username: (map['username'] as String?) ?? '',
        action: (map['action'] as String?) ?? '',
        entityType: (map['entity_type'] as String?) ?? '',
        entityLabel: (map['entity_label'] as String?) ?? '',
      );
}
