import 'package:flutter/material.dart';

import '../../models/audit_log.dart';
import '../../services/database_helper.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';

/// Historial de quién cargó, modificó o eliminó cada dato.
class AuditLogScreen extends StatelessWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de cambios')),
      body: FutureBuilder<List<AuditLog>>(
        future: DatabaseHelper.instance.getAudit(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final logs = snap.data!;
          if (logs.isEmpty) {
            return const EmptyState(
                icon: Icons.history, message: 'Todavía no hay movimientos.');
          }
          return ListView.separated(
            itemCount: logs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final l = logs[i];
              return ListTile(
                dense: true,
                title: Text('${l.username} ${l.action} ${l.entityType}'),
                subtitle: Text('${l.entityLabel}\n${fmtDateTime(l.date)}'),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }
}
