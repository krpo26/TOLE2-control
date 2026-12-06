import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/mileage_log.dart';
import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/survey_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';
import '../../widgets/start_info_card.dart';

/// Pestaña KILOMETRAJE de un TUC.
class MileageTab extends StatelessWidget {
  final Tuc tuc;
  const MileageTab({super.key, required this.tuc});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final logs = tp.mileageOf(tuc.id); // más nuevo primero
    final locked = tp.isLockedFor(tuc.id,
        username: auth.username, isAdmin: auth.isAdmin);
    final canAdd = auth.can(kPermMileageAdd) && !locked;
    final canEdit = auth.can(kPermMileageEdit) && !locked;
    final start = tp.latestHandoverOf(tuc.id);
    final startKm = start?.startKm;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context, null),
              icon: const Icon(Icons.speed),
              label: const Text('Cargar kilometraje'),
            )
          : null,
      body: (logs.isEmpty && startKm == null)
          ? const EmptyState(
              icon: Icons.speed_outlined,
              message: 'Todavía no hay kilometraje cargado para este TUC.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              children: [
                if (start != null && startKm != null)
                  StartInfoCard(
                    icon: Icons.flag_outlined,
                    title: 'Kilometraje de inicio',
                    value: fmtKm(startKm),
                    subtitle: logs.isEmpty
                        ? 'Inicio del relevo: ${fmtDateTime(start.takenAt)} '
                            '· ${start.surveyor}'
                        : 'Recorrido desde el inicio: '
                            '${fmtKm(logs.first.km - startKm)} · '
                            '${fmtDateTime(start.takenAt)}',
                  ),
                if (logs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyState(
                        icon: Icons.speed_outlined,
                        message:
                            'Todavía no hay kilometraje cargado para este TUC.'),
                  )
                else ...[
                  _Summary(logs: logs),
                  const SizedBox(height: 8),
                  for (var i = 0; i < logs.length; i++)
                    _tile(context, logs, i, canEdit),
                ],
              ],
            ),
    );
  }

  Widget _tile(
      BuildContext context, List<MileageLog> logs, int i, bool canEdit) {
    final l = logs[i];
    // El registro anterior en el tiempo es el siguiente de la lista.
    final prev = i + 1 < logs.length ? logs[i + 1] : null;
    final diff = prev == null ? null : l.km - prev.km;
    return Card(
      child: ListTile(
        onTap: () => canEdit
            ? _openForm(context, l)
            : showReadOnlyDetail(context, title: 'Kilometraje', lines: [
                'Kilometraje: ${fmtKm(l.km)}',
                'Fecha: ${fmtDateTime(l.date)}',
                'Relevó: ${l.surveyor}',
                'Dónde: ${l.location}',
              ]),
        leading: const CircleAvatar(child: Icon(Icons.speed)),
        title: Row(
          children: [
            Flexible(
              child: Text(fmtKm(l.km),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            if (diff != null) ...[
              const SizedBox(width: 10),
              Text(
                '${diff >= 0 ? '+' : ''}${fmtInt(diff)} km',
                style: TextStyle(
                  fontSize: 13,
                  color: diff >= 0 ? Colors.green.shade700 : Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: MetaLines(
            date: l.date,
            surveyor: l.surveyor,
            location: l.location,
            createdBy: l.createdBy,
            updatedBy: l.updatedBy,
            updatedAt: l.updatedAt,
          ),
        ),
        isThreeLine: true,
        trailing: Icon(canEdit ? Icons.edit_outlined : null, size: 20),
      ),
    );
  }

  void _openForm(BuildContext context, MileageLog? existing) {
    showEntrySheet<void>(
        context, (_) => MileageFormSheet(tuc: tuc, existing: existing));
  }
}

class _Summary extends StatelessWidget {
  final List<MileageLog> logs;
  const _Summary({required this.logs});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final latest = logs.first;
    final oldest = logs.last;
    final travelled = logs.length > 1 ? latest.km - oldest.km : null;
    return Row(
      children: [
        Expanded(
          child: Card(
            color: scheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Último kilometraje',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 2),
                  Text(fmtKm(latest.km),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ),
        if (travelled != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recorrido registrado',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(fmtKm(travelled),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class MileageFormSheet extends StatefulWidget {
  final Tuc tuc;
  final MileageLog? existing;
  const MileageFormSheet({super.key, required this.tuc, this.existing});

  @override
  State<MileageFormSheet> createState() => _MileageFormSheetState();
}

class _MileageFormSheetState extends State<MileageFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _km;
  late final TextEditingController _surveyor;
  late final TextEditingController _location;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final survey = context.read<SurveyProvider>();
    _km = TextEditingController(text: e == null ? '' : e.km.toString());
    _surveyor = TextEditingController(text: e?.surveyor ?? survey.surveyor);
    _location = TextEditingController(text: e?.location ?? survey.location);
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _km.dispose();
    _surveyor.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final km = parseKm(_km.text)!;

    // Avisa si el kilometraje es menor al último registrado antes de
    // esta fecha (suele ser un error de tipeo).
    final tp = context.read<TucProvider>();
    final before = tp
        .mileageOf(widget.tuc.id)
        .where((l) => l.id != widget.existing?.id && !l.date.isAfter(_date))
        .toList();
    final startKm = tp.latestHandoverOf(widget.tuc.id)?.startKm;
    if (before.isEmpty && startKm != null && km < startKm) {
      final ok = await confirmDialog(context,
          title: 'Kilometraje menor al de inicio',
          message: 'El kilometraje de inicio es ${fmtKm(startKm)} '
              'y estás cargando ${fmtKm(km)}. ¿Guardar igual?',
          confirmLabel: 'Guardar igual');
      if (!ok || !mounted) return;
    }
    if (before.isNotEmpty && km < before.first.km) {
      final ok = await confirmDialog(context,
          title: 'Kilometraje menor al anterior',
          message:
              'El último kilometraje registrado es ${fmtKm(before.first.km)} '
              'y estás cargando ${fmtKm(km)}. ¿Guardar igual?',
          confirmLabel: 'Guardar igual');
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    final actor = context.read<AuthProvider>().username;
    final survey = context.read<SurveyProvider>();
    await tp.saveMileage(
      existing: widget.existing,
      tucId: widget.tuc.id,
      date: _date,
      km: km,
      surveyor: _surveyor.text,
      location: _location.text,
      actor: actor,
    );
    await survey.update(
        surveyor: _surveyor.text.trim(), location: _location.text.trim());
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Eliminar kilometraje',
        message: '¿Eliminar este registro de kilometraje?',
        confirmLabel: 'Eliminar',
        destructive: true);
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context
        .read<TucProvider>()
        .deleteMileage(widget.existing!, actor: actor);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    return SheetFrame(
      title: widget.existing == null
          ? 'Cargar kilometraje · ${widget.tuc.label}'
          : 'Modificar kilometraje · ${widget.tuc.label}',
      saving: _saving,
      onSave: _save,
      onDelete: (widget.existing != null && isAdmin) ? _delete : null,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _km,
                autofocus: widget.existing == null,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                  labelText: 'Kilometraje',
                  prefixIcon: Icon(Icons.speed),
                  suffixText: 'km',
                ),
                validator: (v) {
                  final n = parseKm(v ?? '');
                  if (n == null || n < 0) return 'Ingresá un kilometraje válido';
                  if (n > 9999999) return 'El valor parece demasiado alto';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              DateTimeField(
                  value: _date, onChanged: (d) => setState(() => _date = d)),
              const SizedBox(height: 14),
              SurveyorLocationFields(surveyor: _surveyor, location: _location),
            ],
          ),
        ),
      ],
    );
  }
}
