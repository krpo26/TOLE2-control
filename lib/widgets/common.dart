import 'package:flutter/material.dart';

import '../utils/formatters.dart';

/// Pantalla vacía con ícono y mensaje.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: color),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: 16)),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// Etiqueta de color (NUEVO / VIEJO).
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusBadge(
      {super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(label,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Aceptar',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                  foregroundColor: Theme.of(ctx).colorScheme.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Detalle de solo lectura (usuarios sin permiso de edición).
Future<void> showReadOnlyDetail(
  BuildContext context, {
  required String title,
  required List<String> lines,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final l in lines) Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(l),
        )],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
      ],
    ),
  );
}

/// Línea de metadatos "Relevó: X · Lugar: Y".
class MetaLines extends StatelessWidget {
  final DateTime date;
  final String surveyor;
  final String location;
  final String? createdBy;
  final String? updatedBy;
  final DateTime? updatedAt;

  const MetaLines({
    super.key,
    required this.date,
    required this.surveyor,
    required this.location,
    this.createdBy,
    this.updatedBy,
    this.updatedAt,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    final muted = style?.copyWith(color: Theme.of(context).colorScheme.outline);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(fmtDateTime(date), style: style),
        Text('Relevó: ${surveyor.isEmpty ? '—' : surveyor}', style: style),
        Text('Dónde: ${location.isEmpty ? '—' : location}', style: style),
        if (createdBy != null &&
            createdBy!.isNotEmpty &&
            createdBy!.toLowerCase() != surveyor.toLowerCase())
          Text('Cargado por: $createdBy', style: muted),
        if (updatedBy != null && updatedAt != null)
          Text('Modificado por $updatedBy el ${fmtDateTime(updatedAt!)}',
              style: muted),
      ],
    );
  }
}
