import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/handover.dart';
import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/survey_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';

/// Pestaña RELEVO de un TUC: ingreso (hacerse cargo y a quién se releva)
/// y egreso (dejar el TUC). Mientras se está a cargo de un TUC solo se
/// puede cargar datos de ese TUC; al dejarlo se puede ver, controlar o
/// hacerse cargo de otro.
class HandoverTab extends StatelessWidget {
  final Tuc tuc;
  const HandoverTab({super.key, required this.tuc});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final history = tp.handoversOf(tuc.id);
    final open = tp.openHandoverOf(tuc.id);
    final mine = tp.myOpenHandover(auth.username);
    final canHandover = auth.isAdmin ||
        auth.can(kPermFuelAdd) ||
        auth.can(kPermMileageAdd) ||
        auth.can(kPermNotesAdd);
    final iAmInCharge = open != null && open.createdBy == auth.username;
    final inChargeElsewhere = mine != null && mine.tucId != tuc.id;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        _StatusCard(
          open: open,
          iAmInCharge: iAmInCharge,
          canHandover: canHandover,
          inChargeElsewhere: inChargeElsewhere,
          elsewhereLabel:
              mine == null ? '' : tp.labelOfTuc(mine.tucId),
          canForceClose: auth.isAdmin,
          onTake: () => showEntrySheet<void>(
              context, (_) => TakeChargeSheet(tuc: tuc)),
          onLeave: open == null
              ? null
              : () => showEntrySheet<void>(
                  context, (_) => LeaveChargeSheet(tuc: tuc, handover: open)),
        ),
        const SizedBox(height: 12),
        Text('Historial de relevos',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        if (history.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: EmptyState(
                icon: Icons.swap_horiz,
                message: 'Todavía no hay relevos de este TUC.'),
          )
        else
          for (final h in history) _HandoverTile(h: h),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  final Handover? open;
  final bool iAmInCharge;
  final bool canHandover;
  final bool inChargeElsewhere;
  final String elsewhereLabel;
  final bool canForceClose;
  final VoidCallback onTake;
  final VoidCallback? onLeave;

  const _StatusCard({
    required this.open,
    required this.iAmInCharge,
    required this.canHandover,
    required this.inChargeElsewhere,
    required this.elsewhereLabel,
    required this.canForceClose,
    required this.onTake,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final o = open;
    final Color color;
    final String title;
    if (o == null) {
      color = scheme.outline;
      title = 'TUC libre (nadie a cargo)';
    } else if (iAmInCharge) {
      color = Colors.green.shade700;
      title = 'Estás a cargo de este TUC';
    } else {
      color = Colors.orange.shade800;
      title = 'A cargo de ${o.surveyor}';
    }
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(o == null ? Icons.lock_open : Icons.lock_outline,
                    color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: color)),
                ),
              ],
            ),
            if (o != null) ...[
              const SizedBox(height: 10),
              Text('Desde: ${fmtDateTime(o.takenAt)}'),
              Text('Relevó a: ${o.relievedPerson}'),
              Text('Dónde: ${o.location}'),
              Text('Km de inicio: ${o.startKm == null ? '—' : fmtKm(o.startKm!)}'),
              Text('Combustible al inicio (aprox.): ${o.startFuelText}'),
            ],
            const SizedBox(height: 14),
            if (!canHandover)
              Text(
                'Tu usuario no tiene permisos para cargar datos, por eso solo '
                'puede ver los relevos.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.outline),
              )
            else if (iAmInCharge || (o != null && canForceClose))
              FilledButton.icon(
                onPressed: onLeave,
                icon: const Icon(Icons.logout),
                label: Text(iAmInCharge
                    ? 'Dejar TUC (egreso)'
                    : 'Cerrar relevo (administrador)'),
              ),
            if (canHandover && !iAmInCharge) ...[
              if (o != null && canForceClose) const SizedBox(height: 8),
              if (inChargeElsewhere)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Estás a cargo de $elsewhereLabel. Al hacerte cargo de '
                    'este TUC se deja ese automáticamente.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              FilledButton.icon(
                onPressed: onTake,
                icon: const Icon(Icons.login),
                label: Text(o == null
                    ? 'Hacerme cargo del TUC (ingreso)'
                    : 'Relevar y hacerme cargo (ingreso)'),
              ),
            ],
            if (iAmInCharge) ...[
              const SizedBox(height: 8),
              Text(
                'Mientras estés a cargo solo podés cargar combustible, '
                'kilometraje y novedades de este TUC. Los demás TUC los ves '
                'pero no los podés modificar hasta dejar este (botón Dejar TUC) o hacerte cargo de otro.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HandoverTile extends StatelessWidget {
  final Handover h;
  const _HandoverTile({required this.h});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.outline);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(h.isOpen ? Icons.login : Icons.swap_horiz, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${h.surveyor} relevó a ${h.relievedPerson}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                if (h.isOpen)
                  const StatusBadge(
                      label: 'A CARGO',
                      color: Colors.green,
                      icon: Icons.check_circle_outline),
              ],
            ),
            const SizedBox(height: 6),
            Text('Ingreso: ${fmtDateTime(h.takenAt)} · ${h.location}'),
            Text(
                'Inicio: ${h.startKm == null ? '—' : fmtKm(h.startKm!)} · '
                'combustible ${h.startFuelText}'),
            if (!h.isOpen) ...[
              const SizedBox(height: 4),
              Text('Egreso: ${fmtDateTime(h.leftAt!)}'),
              Text(
                  'Fin: ${h.endKm == null ? 'km no informado' : fmtKm(h.endKm!)} · '
                  'combustible ${h.endFuelText}'),
            ],
            if (h.createdBy != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Usuario: ${h.createdBy}', style: muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Elige un nivel aproximado de combustible (se puede quitar tocándolo
/// de nuevo).
class FuelLevelPicker extends StatelessWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  const FuelLevelPicker(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final l in kFuelLevels)
          ChoiceChip(
            label: Text(l),
            selected: value == l,
            onSelected: (sel) => onChanged(sel ? l : null),
          ),
      ],
    );
  }
}

/// Ingreso: a quién se releva + km de inicio + combustible aproximado.
class TakeChargeSheet extends StatefulWidget {
  final Tuc tuc;
  const TakeChargeSheet({super.key, required this.tuc});

  @override
  State<TakeChargeSheet> createState() => _TakeChargeSheetState();
}

class _TakeChargeSheetState extends State<TakeChargeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _relieved = TextEditingController();
  final _km = TextEditingController();
  final _liters = TextEditingController();
  late final TextEditingController _surveyor;
  late final TextEditingController _location;
  String? _level;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final survey = context.read<SurveyProvider>();
    _surveyor = TextEditingController(text: survey.surveyor);
    _location = TextEditingController(text: survey.location);
  }

  @override
  void dispose() {
    _relieved.dispose();
    _km.dispose();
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
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<TucProvider>().takeCharge(
          tucId: widget.tuc.id,
          actor: actor,
          surveyor: _surveyor.text,
          relievedPerson: _relieved.text,
          location: _location.text,
          startKm: parseKm(_km.text)!,
          fuelLevel: _level,
          fuelLiters: parseDecimal(_liters.text),
        );
    if (!mounted) return;
    if (error != null) {
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    await survey.update(
        surveyor: _surveyor.text.trim(), location: _location.text.trim());
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
        content: Text('Te hiciste cargo de ${widget.tuc.label}')));
  }

  @override
  Widget build(BuildContext context) {
    final tp = context.read<TucProvider>();
    final lastKm = tp.mileageOf(widget.tuc.id);
    final mine =
        tp.myOpenHandover(context.read<AuthProvider>().username);
    return SheetFrame(
      title: 'Hacerme cargo · ${widget.tuc.label}',
      saving: _saving,
      onSave: _save,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mine != null && mine.tucId != widget.tuc.id)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    'Se va a dejar ${tp.labelOfTuc(mine.tucId)} '
                    'automáticamente.',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              TextFormField(
                controller: _relieved,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'A quién se releva',
                  helperText: 'Quien entrega el TUC',
                  prefixIcon: Icon(Icons.swap_horiz),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Campo obligatorio'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _km,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Kilometraje de inicio',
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
              const SizedBox(height: 14),
              Text('Combustible al inicio (aproximado)',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 6),
              FuelLevelPicker(
                  value: _level, onChanged: (v) => setState(() => _level = v)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _liters,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Litros aproximados (opcional)',
                  prefixIcon: Icon(Icons.local_gas_station_outlined),
                  suffixText: 'L',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = parseDecimal(v);
                  if (n == null || n < 0 || n > 2000) {
                    return 'Ingresá una cantidad válida';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              SurveyorLocationFields(surveyor: _surveyor, location: _location),
            ],
          ),
        ),
      ],
    );
  }
}

/// Egreso: se deja el TUC (km y combustible finales opcionales).
class LeaveChargeSheet extends StatefulWidget {
  final Tuc tuc;
  final Handover handover;
  const LeaveChargeSheet(
      {super.key, required this.tuc, required this.handover});

  @override
  State<LeaveChargeSheet> createState() => _LeaveChargeSheetState();
}

class _LeaveChargeSheetState extends State<LeaveChargeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _km = TextEditingController();
  final _liters = TextEditingController();
  String? _level;
  bool _saving = false;

  @override
  void dispose() {
    _km.dispose();
    _liters.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final actor = context.read<AuthProvider>().username;
    final messenger = ScaffoldMessenger.of(context);
    await context.read<TucProvider>().leaveCharge(
          widget.handover,
          actor: actor,
          endKm: parseKm(_km.text),
          fuelLevel: _level,
          fuelLiters: parseDecimal(_liters.text),
        );
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
        content: Text('Dejaste ${widget.tuc.label}. Ya podés hacerte '
            'cargo de otro TUC.')));
  }

  @override
  Widget build(BuildContext context) {
    final startKm = widget.handover.startKm;
    return SheetFrame(
      title: 'Dejar TUC · ${widget.tuc.label}',
      saving: _saving,
      onSave: _save,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                  'Al dejar el TUC podés ver, controlar o hacerte cargo de '
                  'otro. Los datos finales son opcionales.'),
              const SizedBox(height: 14),
              TextFormField(
                controller: _km,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Kilometraje al dejarlo (opcional)',
                  helperText: startKm == null
                      ? null
                      : 'Km de inicio: ${fmtKm(startKm)}',
                  prefixIcon: const Icon(Icons.speed),
                  suffixText: 'km',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = parseKm(v);
                  if (n == null || n < 0) return 'Ingresá un kilometraje válido';
                  if (startKm != null && n < startKm) {
                    return 'No puede ser menor al km de inicio '
                        '(${fmtKm(startKm)})';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text('Combustible al dejarlo (aproximado)',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 6),
              FuelLevelPicker(
                  value: _level, onChanged: (v) => setState(() => _level = v)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _liters,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Litros aproximados (opcional)',
                  prefixIcon: Icon(Icons.local_gas_station_outlined),
                  suffixText: 'L',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = parseDecimal(v);
                  if (n == null || n < 0 || n > 2000) {
                    return 'Ingresá una cantidad válida';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
