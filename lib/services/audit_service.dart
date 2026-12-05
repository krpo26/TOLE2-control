import 'package:uuid/uuid.dart';

import '../models/audit_log.dart';
import 'database_helper.dart';

/// Deja constancia de quién creó, modificó o borró cada dato.
/// Nunca rompe la operación principal si falla el registro.
class AuditService {
  AuditService._();

  static Future<void> log({
    required String actor,
    required String action,
    required String entityType,
    required String entityLabel,
  }) async {
    try {
      await DatabaseHelper.instance.insertAudit(AuditLog(
        id: const Uuid().v4(),
        date: DateTime.now(),
        username: actor,
        action: action,
        entityType: entityType,
        entityLabel: entityLabel,
      ));
    } catch (_) {}
  }
}
