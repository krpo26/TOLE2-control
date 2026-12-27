import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/base_check.dart';
import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';

/// Color de un nivel: verde (lleno) a rojo (mínimo).
Color _levelColor(List<String> levels, String value) {
  final i = levels.indexOf(value);
  if (i < 0) return Colors.grey;
  final t = levels.length == 1 ? 0.0 : i / (levels.length - 1);
  if (t <= 0.0) return Colors.green.shade700;
  if (t < 0.5) return Colors.lightGreen.shade800;
  if (t < 0.75) return Colors.orange.shade800;
  if (t < 1.0) return Colors.deepOrange.shade700;
  return Colors.red.shade700;
}

/// Pestaña BASE: control de los TUC que están en base (kilometraje, nivel
/// de aceite, nivel de combustible y novedades). Solo se carga si el TUC
/// está en base, es decir, si nadie se hizo cargo de él.
class BaseTab extends StatelessWidget {
  final Tuc tuc;
  const BaseTab({super.key, required this.tuc});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final checks = tp.baseChecksOf(tuc.id);
    final inBase = tp.isInBase(tuc.id);
    final open = tp.openHandoverOf(tuc.id);
    final locked = tp.isLockedFor(tuc.id,
        username: auth.username, isAdmin: auth.isAdmin);
    final canAdd = auth.can(kPermBaseAdd) && !locked && inBase;
    final canEdit = auth.can(kPermBaseEdit) && !locked;
    final repeated = repeatedNovelties(checks);
    final scheme = Theme.of(context).colorScheme;
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: scheme.outline);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => showEntrySheet<void>(
                  context, (_) => BaseCheckFormSheet(tuc: tuc)),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Controlar en base'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        children: [
          // Estado: en base o fuera de base
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                  color: inBase ? Colors.green.shade700 : Colors.orange.shade800,
                  width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(inBase ? Icons.warehouse_outlined : Icons.directions_car,
                      color: inBase
                          ? Colors.green.shade700
                          : Colors.orange.shade800),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(inBase ? 'TUC en base' : 'TUC fuera de base',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                        Text(
                          inBase
                              ? 'Se puede controlar.'
                              : 'A cargo de ${open!.surveyor} desde '
                                  '${fmtDateTime(open.takenAt)}. Solo se controla '
                                  'cuando vuelve a base.',
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (repeated.isNotEmpty) ...[
            const SizedBox(height: 4),
            Card(
              color: scheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.repeat, size: 20),
                      const SizedBox(width: 8),
                      Text('Novedades que se repiten',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ]),
                    const SizedBox(height: 6),
                    for (final r in repeated)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                            '• ${r.text} (${r.count} controles, última '
                            '${fmtDate(r.last)})'),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          if (checks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: EmptyState(
                  icon: Icons.fact_check_outlined,
                  message: 'Todavía no hay controles en base de este TUC.'),
            )
          else
            for (final c in checks)
              _CheckTile(
                tuc: tuc,
                check: c,
                all: checks,
                canEdit: canEdit,
              ),
        ],
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  final Tuc tuc;
  final BaseCheck check;
  final List<BaseCheck> all;
  final bool canEdit;
  const _CheckTile({
    required this.tuc,
    required this.check,
    required this.all,
    required this.canEdit,
  });

  @override
  Widget build(BuildContext context) {
    final c = check;
    final scheme = Theme.of(context).colorScheme;
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: scheme.outline);
    final same = similarNovelties(c.novelty, all, excludeId: c.id);
    final total = same.length + 1; // contando este control

    void open() {
      if (canEdit) {
        showEntrySheet<void>(
            context, (_) => BaseCheckFormSheet(tuc: tuc, existing: c));
      } else {
        showReadOnlyDetail(context, title: 'Control en base', lines: [
          'Fecha: ${fmtDateTime(c.date)}',
          'Kilometraje: ${fmtKm(c.km)}',
          'Aceite: ${c.oil}',
          'Combustible: ${c.fuel}',
          'Novedad: ${c.hasNovelty ? c.novelty : 'sin novedades'}',
          if (c.createdBy != null) 'Controló: ${c.createdBy}',
        ]);
      }
    }

    return Card(
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(fmtDateTime(c.date),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  Text(fmtKm(c.km),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  if (canEdit)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.edit_outlined, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  _LevelChip(
                      icon: Icons.oil_barrel_outlined,
                      label: 'Aceite: ${c.oil}',
                      color: _levelColor(kOilLevels, c.oil)),
                  _LevelChip(
                      icon: Icons.local_gas_station,
                      label: 'Combustible: ${c.fuel}',
                      color: _levelColor(kBaseFuelLevels, c.fuel)),
                ],
              ),
              const SizedBox(height: 8),
              if (!c.hasNovelty)
                Text('Sin novedades', style: muted)
              else ...[
                Text(c.novelty),
                const SizedBox(height: 4),
                if (total >= 2)
                  StatusBadge(
                      label: 'SE REPITE · $total controles',
                      color: Colors.orange,
                      icon: Icons.repeat)
                else
                  const StatusBadge(
                      label: 'NUEVA',
                      color: Colors.green,
                      icon: Icons.fiber_new),
              ],
              if (c.createdBy != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Controló: ${c.createdBy}', style: muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _LevelChip(
      {required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Selector de un nivel (aceite o combustible).
class _LevelPicker extends StatelessWidget {
  final List<String> levels;
  final String? value;
  final ValueChanged<String> onChanged;
  const _LevelPicker(
      {required this.levels, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final l in levels)
          ChoiceChip(
            label: Text(l),
            selected: value == l,
            selectedColor: _levelColor(levels, l).withValues(alpha: 0.25),
            side: BorderSide(
                color: value == l ? _levelColor(levels, l) : Colors.grey),
            onSelected: (_) => onChanged(l),
          ),
      ],
    );
  }
}

/// Control de un TUC en base: kilometraje, aceite, combustible y novedad.
class BaseCheckFormSheet extends StatefulWidget {
  final Tuc tuc;
  final BaseCheck? existing;
  const BaseCheckFormSheet({super.key, required this.tuc, this.existing});

  @override
  State<BaseCheckFormSheet> createState() => _BaseCheckFormSheetState();
}

class _BaseCheckFormSheetState extends State<BaseCheckFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _km;
  late final TextEditingController _novelty;
  late DateTime _date;
  String? _oil;
  String? _fuel;
  String? _levelError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _km = TextEditingController(text: e?.km.toString() ?? '');
    _novelty = TextEditingController(text: e?.novelty ?? '');
    _date = e?.date ?? DateTime.now();
    _oil = e?.oil;
    _fuel = e?.fuel;
  }

  @override
  void dispose() {
    _km.dispose();
    _novelty.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final okForm = _formKey.currentState!.validate();
    if (_oil == null || _fuel == null) {
      setState(() => _levelError = 'Elegí el nivel de aceite y de combustible');
    } else {
      setState(() => _levelError = null);
    }
    if (!okForm || _oil == null || _fuel == null) return;

    final tp = context.read<TucProvider>();
    final actor = context.read<AuthProvider>().username;
    final km = parseKm(_km.text)!;

    // Aviso si el km es menor al anterior (no bloquea).
    final before = tp
        .mileageOf(widget.tuc.id)
        .where((m) => m.id != widget.existing?.id && m.date.isBefore(_date))
        .toList();
    if (before.isNotEmpty && km < before.first.km) {
      final ok = await confirmDialog(context,
          title: 'Kilometraje menor al anterior',
          message: 'El kilometraje anterior es ${fmtKm(before.first.km)} y '
              'estás cargando ${fmtKm(km)}. ¿Guardar igual?',
          confirmLabel: 'Guardar igual');
      if (!ok || !mounted) return;
    }

    setState(() => _saving = true);
    await tp.saveBaseCheck(
      existing: widget.existing,
      tucId: widget.tuc.id,
      date: _date,
      km: km,
      oil: _oil!,
      fuel: _fuel!,
      novelty: _novelty.text,
      actor: actor,
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Eliminar control',
        message: '¿Eliminar este control en base?',
        confirmLabel: 'Eliminar',
        destructive: true);
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context
        .read<TucProvider>()
        .deleteBaseCheck(widget.existing!, actor: actor);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final tp = context.read<TucProvider>();
    final checks = tp.baseChecksOf(widget.tuc.id);
    final text = _novelty.text.trim();
    final same = similarNovelties(text, checks, excludeId: widget.existing?.id);
    final scheme = Theme.of(context).colorScheme;
    final lastKm = tp.mileageOf(widget.tuc.id);

    return SheetFrame(
      title: widget.existing == null
          ? 'Control en base · ${widget.tuc.label}'
          : 'Modificar control · ${widget.tuc.label}',
      saving: _saving,
      onSave: _save,
      onDelete: (widget.existing != null && auth.isAdmin) ? _delete : null,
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
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Kilometraje',
                  helperText: lastKm.isEmpty
                      ? null
                      : 'Último km registrado: ${fmtKm(lastKm.first.km)}',
                  prefixIcon: const Icon(Icons.speed),
                  suffixText: 'km',
                ),
                validator: (v) {
                  final n = parseKm(v ?? '');
                  if (n == null || n < 0) return 'Ingresá el kilometraje';
                  if (n > 9999999) return 'El valor parece demasiado alto';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Text('Aceite', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              _LevelPicker(
                  levels: kOilLevels,
                  value: _oil,
                  onChanged: (v) => setState(() => _oil = v)),
              const SizedBox(height: 16),
              Text('Combustible',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              _LevelPicker(
                  levels: kBaseFuelLevels,
                  value: _fuel,
                  onChanged: (v) => setState(() => _fuel = v)),
              if (_levelError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_levelError!,
                      style: TextStyle(color: scheme.error, fontSize: 12)),
                ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _novelty,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Novedades (opcional)',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes),
                ),
              ),
              if (text.length >= 3) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (same.isEmpty ? kGreen : Colors.orange)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: same.isEmpty ? kGreen : Colors.orange),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(same.isEmpty ? Icons.fiber_new : Icons.repeat,
                          color: same.isEmpty ? kGreen : Colors.orange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          same.isEmpty
                              ? 'NUEVA: todavía no figuraba en los controles '
                                  'de este TUC.'
                              : 'SE REPITE: ya figura en ${same.length} '
                                  'control(es). Última vez: '
                                  '${fmtDate(same.first.date)}. Se guarda igual '
                                  'para llevar la cuenta.',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              DateTimeField(
                  value: _date, onChanged: (d) => setState(() => _date = d)),
            ],
          ),
        ),
      ],
    );
  }
}

const Color kGreen = Color(0xFF2E7D32);
