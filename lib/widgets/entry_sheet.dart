import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/survey_provider.dart';
import '../utils/formatters.dart';

/// Abre un formulario como hoja inferior.
Future<T?> showEntrySheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: builder(ctx),
    ),
  );
}

/// Marco común de los formularios: título, contenido, Guardar y (si
/// corresponde) Eliminar.
class SheetFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final VoidCallback? onDelete;
  final bool saving;

  const SheetFrame({
    super.key,
    required this.title,
    required this.children,
    required this.onSave,
    this.onDelete,
    this.saving = false,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ...children,
          const SizedBox(height: 20),
          Row(
            children: [
              if (onDelete != null) ...[
                OutlinedButton.icon(
                  onPressed: saving ? null : onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Eliminar'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: saving ? null : onSave,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Guardar'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2020),
    lastDate: now.add(const Duration(days: 1)),
  );
  if (d == null) return null;
  if (!context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

/// Campo de fecha y hora (toca para cambiar).
class DateTimeField extends StatelessWidget {
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  const DateTimeField(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () async {
        final picked = await pickDateTime(context, value);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: const InputDecoration(
 border: const OutlineInputBorder(),
          labelText: 'Fecha y hora',
          prefixIcon: Icon(Icons.event),
        ),
        child: Text(fmtDateTime(value)),
      ),
    );
  }
}

/// "Nombre de quien releva" + "Dónde se releva el TUC" (con sugerencias
/// de lugares usados antes). Debe estar dentro de un Form.
class SurveyorLocationFields extends StatefulWidget {
  final TextEditingController surveyor;
  final TextEditingController location;

  const SurveyorLocationFields(
      {super.key, required this.surveyor, required this.location});

  @override
  State<SurveyorLocationFields> createState() =>
      _SurveyorLocationFieldsState();
}

class _SurveyorLocationFieldsState extends State<SurveyorLocationFields> {
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    context.read<SurveyProvider>().recentLocations().then((list) {
      if (mounted) setState(() => _recent = list);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.surveyor,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
 border: const OutlineInputBorder(),
            labelText: 'Nombre de quien releva',
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: widget.location,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
 border: const OutlineInputBorder(),
            labelText: 'Dónde se releva el TUC',
            prefixIcon: Icon(Icons.place_outlined),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
        ),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            children: [
              for (final loc in _recent)
                ActionChip(
                  label: Text(loc),
                  onPressed: () =>
                      setState(() => widget.location.text = loc),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
