import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/fuel_log.dart';
import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/survey_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';
import '../../widgets/start_info_card.dart';

/// Pestaña COMBUSTIBLE de un TUC: cantidad de litros que se carga,
/// quién releva y dónde.
class FuelTab extends StatelessWidget {
  final Tuc tuc;
  const FuelTab({super.key, required this.tuc});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final logs = tp.fuelOf(tuc.id);
    final locked = tp.isLockedFor(tuc.id,
        username: auth.username, isAdmin: auth.isAdmin);
    final canAdd = auth.can(kPermFuelAdd) && !locked;
    final canEdit = auth.can(kPermFuelEdit) && !locked;
    final start = tp.latestHandoverOf(tuc.id);

    final now = DateTime.now();
    final monthTotal = logs
        .where((l) => l.date.year == now.year && l.date.month == now.month)
        .fold<double>(0, (s, l) => s + l.liters);
    final total = logs.fold<double>(0, (s, l) => s + l.liters);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context, null),
              icon: const Icon(Icons.local_gas_station),
              label: const Text('Cargar combustible'),
            )
          : null,
      body: (logs.isEmpty && start == null)
          ? const EmptyState(
              icon: Icons.local_gas_station_outlined,
              message: 'Todavía no hay cargas de combustible para este TUC.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              children: [
                if (start != null)
                  StartInfoCard(
                    icon: Icons.local_gas_station_outlined,
                    title: 'Combustible al inicio (aprox.)',
                    value: start.startFuelText,
                    subtitle: 'Inicio del relevo: ${fmtDateTime(start.takenAt)} '
                        '· ${start.surveyor}',
                  ),
                if (logs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: EmptyState(
                        icon: Icons.local_gas_station_outlined,
                        message:
                            'Todavía no hay cargas de combustible para este TUC.'),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                          child: _SummaryCard(
                              title: 'Este mes', value: fmtLiters(monthTotal))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _SummaryCard(
                              title: 'Total cargado',
                              value: fmtLiters(total))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final l in logs)
                    Card(
                      child: ListTile(
                        onTap: () => canEdit
                            ? _openForm(context, l)
                            : showReadOnlyDetail(context,
                                title: 'Carga de combustible',
                                lines: [
                                  'Cantidad: ${fmtLiters(l.liters)}',
                                  'Fecha: ${fmtDateTime(l.date)}',
                                  'Relevó: ${l.surveyor}',
                                  'Dónde: ${l.location}',
                                ]),
                        leading: const CircleAvatar(
                            child: Icon(Icons.local_gas_station)),
                        title: Text(fmtLiters(l.liters),
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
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
                        trailing: Icon(canEdit ? Icons.edit_outlined : null,
                            size: 20),
                      ),
                    ),
                ],
              ],
            ),
    );
  }

  void _openForm(BuildContext context, FuelLog? existing) {
    showEntrySheet<void>(
        context, (_) => FuelFormSheet(tuc: tuc, existing: existing));
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  const _SummaryCard({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(value,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

class FuelFormSheet extends StatefulWidget {
  final Tuc tuc;
  final FuelLog? existing;
  const FuelFormSheet({super.key, required this.tuc, this.existing});

  @override
  State<FuelFormSheet> createState() => _FuelFormSheetState();
}

class _FuelFormSheetState extends State<FuelFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _liters;
  late final TextEditingController _surveyor;
  late final TextEditingController _location;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final survey = context.read<SurveyProvider>();
    _liters = TextEditingController(
        text: e == null ? '' : e.liters.toString().replaceAll('.', ','));
    _surveyor = TextEditingController(text: e?.surveyor ?? survey.surveyor);
    _location = TextEditingController(text: e?.location ?? survey.location);
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _liters.dispose();
    _surveyor.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final actor = context.read<AuthProvider>().username;
    final survey = context.read<SurveyProvider>();
    await context.read<TucProvider>().saveFuel(
          existing: widget.existing,
          tucId: widget.tuc.id,
          date: _date,
          liters: parseDecimal(_liters.text)!,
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
        title: 'Eliminar carga',
        message: '¿Eliminar esta carga de combustible?',
        confirmLabel: 'Eliminar',
        destructive: true);
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context
        .read<TucProvider>()
        .deleteFuel(widget.existing!, actor: actor);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    return SheetFrame(
      title: widget.existing == null
          ? 'Cargar combustible · ${widget.tuc.label}'
          : 'Modificar carga · ${widget.tuc.label}',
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
                controller: _liters,
                autofocus: widget.existing == null,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                  labelText: 'Cantidad que carga (litros)',
                  prefixIcon: Icon(Icons.local_gas_station_outlined),
                  suffixText: 'L',
                ),
                validator: (v) {
                  final n = parseDecimal(v ?? '');
                  if (n == null || n <= 0) return 'Ingresá una cantidad válida';
                  if (n > 2000) return 'La cantidad parece demasiado alta';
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
