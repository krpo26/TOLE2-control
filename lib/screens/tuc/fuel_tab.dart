import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/fuel_log.dart';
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
import 'mileage_tab.dart';
import 'stations_tab.dart';

/// Un renglón de la lista: una carga de combustible (con su kilometraje y
/// estación) o un kilometraje suelto cargado antes de unir las pestañas.
class _Entry {
  final DateTime date;
  final FuelLog? fuel;
  final MileageLog? mileage;
  _Entry.fuel(FuelLog f)
      : date = f.date,
        fuel = f,
        mileage = null;
  _Entry.km(MileageLog m)
      : date = m.date,
        fuel = null,
        mileage = m;

  int? get km => fuel != null ? fuel!.km : mileage!.km;
}

/// Pestaña COMBUSTIBLE: cada carga lleva litros, kilómetros y estación de
/// servicio, con fecha y hora, a nombre de quien se hizo cargo del TUC.
class FuelTab extends StatelessWidget {
  final Tuc tuc;
  const FuelTab({super.key, required this.tuc});

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final fuel = tp.fuelOf(tuc.id);
    final fuelIds = fuel.map((f) => f.id).toSet();
    final loose =
        tp.mileageOf(tuc.id).where((m) => !fuelIds.contains(m.id)).toList();
    final entries = <_Entry>[
      for (final f in fuel) _Entry.fuel(f),
      for (final m in loose) _Entry.km(m),
    ]..sort((a, b) => b.date.compareTo(a.date));

    final locked = tp.isLockedFor(tuc.id,
        username: auth.username, isAdmin: auth.isAdmin);
    final canAdd =
        (auth.can(kPermFuelAdd) || auth.can(kPermMileageAdd)) && !locked;
    final canEdit =
        (auth.can(kPermFuelEdit) || auth.can(kPermMileageEdit)) && !locked;
    final start = tp.latestHandoverOf(tuc.id);
    final startKm = start?.startKm;

    final now = DateTime.now();
    final monthTotal = fuel
        .where((l) => l.date.year == now.year && l.date.month == now.month)
        .fold<double>(0, (s, l) => s + l.liters);
    final total = fuel.fold<double>(0, (s, l) => s + l.liters);
    final kms = [for (final e in entries) if (e.km != null) e.km!];
    final lastKm = kms.isEmpty ? null : kms.reduce((a, b) => a > b ? a : b);
    final firstKm = startKm ??
        (kms.isEmpty ? null : kms.reduce((a, b) => a < b ? a : b));

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => showEntrySheet<void>(
                  context, (_) => FuelFormSheet(tuc: tuc)),
              icon: const Icon(Icons.local_gas_station),
              label: const Text('Cargar combustible'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        children: [
          if (start != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: StartInfoCard(
                    icon: Icons.local_gas_station_outlined,
                    title: 'Combustible al inicio (aprox.)',
                    value: start.startFuelText,
                  ),
                ),
                if (startKm != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: StartInfoCard(
                      icon: Icons.flag_outlined,
                      title: 'Kilómetros al inicio',
                      value: fmtKm(startKm),
                    ),
                  ),
                ],
              ],
            ),
          if (entries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: EmptyState(
                  icon: Icons.local_gas_station_outlined,
                  message: 'Todavía no hay cargas de combustible para este TUC.'),
            )
          else ...[
            Row(
              children: [
                Expanded(
                    child: _SummaryCard(
                        title: 'Litros este mes', value: fmtLiters(monthTotal))),
                const SizedBox(width: 8),
                Expanded(
                    child: _SummaryCard(
                        title: 'Total cargado', value: fmtLiters(total))),
              ],
            ),
            if (lastKm != null)
              Row(
                children: [
                  Expanded(
                      child: _SummaryCard(
                          title: 'Último kilometraje', value: fmtKm(lastKm))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _SummaryCard(
                          title: 'Recorrido registrado',
                          value: firstKm == null
                              ? '—'
                              : fmtKm(lastKm - firstKm))),
                ],
              ),
            const SizedBox(height: 8),
            for (var i = 0; i < entries.length; i++)
              _EntryTile(
                tuc: tuc,
                entry: entries[i],
                // Kilómetros desde el registro anterior que tenga km.
                kmSincePrev: _kmSincePrev(entries, i),
                canEdit: canEdit,
              ),
          ],
        ],
      ),
    );
  }

  static int? _kmSincePrev(List<_Entry> entries, int i) {
    final km = entries[i].km;
    if (km == null) return null;
    for (var j = i + 1; j < entries.length; j++) {
      final prev = entries[j].km;
      if (prev != null) return km - prev;
    }
    return null;
  }
}

class _EntryTile extends StatelessWidget {
  final Tuc tuc;
  final _Entry entry;
  final int? kmSincePrev;
  final bool canEdit;

  const _EntryTile({
    required this.tuc,
    required this.entry,
    required this.kmSincePrev,
    required this.canEdit,
  });

  @override
  Widget build(BuildContext context) {
    final f = entry.fuel;
    final m = entry.mileage;
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.outline);

    final title = f != null
        ? '${fmtLiters(f.liters)}  ·  ${f.km == null ? 'sin km' : fmtKm(f.km!)}'
        : fmtKm(m!.km);
    final lines = <String>[
      if (f != null && f.station.isNotEmpty) 'Estación: ${f.station}',
      if (kmSincePrev != null && kmSincePrev! > 0)
        'Recorrido desde el registro anterior: ${fmtKm(kmSincePrev!)}',
      if (kmSincePrev != null && kmSincePrev! < 0)
        'Atención: menor que el registro anterior',
      'Fecha: ${fmtDateTime(entry.date)}',
      'A nombre de: ${f?.surveyor ?? m!.surveyor}',
      if ((f?.createdBy ?? m!.createdBy) != null)
        'Cargado por: ${f?.createdBy ?? m!.createdBy}',
      if ((f?.updatedBy ?? m?.updatedBy) != null)
        'Modificado por: ${f?.updatedBy ?? m?.updatedBy}',
    ];

    void open() {
      if (f != null) {
        if (canEdit) {
          showEntrySheet<void>(
              context, (_) => FuelFormSheet(tuc: tuc, existing: f));
        } else {
          showReadOnlyDetail(context, title: 'Carga de combustible', lines: [
            'Litros: ${fmtLiters(f.liters)}',
            'Kilómetros: ${f.km == null ? '—' : fmtKm(f.km!)}',
            if (f.station.isNotEmpty) 'Estación: ${f.station}',
            ...lines.where((l) => l.startsWith('Fecha') || l.startsWith('A nombre')),
          ]);
        }
      } else if (canEdit) {
        showEntrySheet<void>(
            context, (_) => MileageFormSheet(tuc: tuc, existing: m));
      } else {
        showReadOnlyDetail(context,
            title: 'Kilometraje', lines: ['Kilómetros: ${fmtKm(m!.km)}', ...lines]);
      }
    }

    return Card(
      child: ListTile(
        onTap: open,
        leading: CircleAvatar(
            child: Icon(f != null ? Icons.local_gas_station : Icons.speed)),
        title: Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final l in lines) Text(l, style: muted)],
          ),
        ),
        isThreeLine: true,
        trailing: canEdit ? const Icon(Icons.edit_outlined, size: 20) : null,
      ),
    );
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
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

/// Carga de combustible: litros, kilómetros, estación de servicio y fecha
/// y hora. Queda a nombre de quien está a cargo del TUC (no se escribe).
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
  late final TextEditingController _km;
  late final TextEditingController _station;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _liters = TextEditingController(
        text: e == null ? '' : e.liters.toString().replaceAll('.', ','));
    _km = TextEditingController(text: e?.km?.toString() ?? '');
    _station = TextEditingController(text: e?.station ?? '');
    _date = e?.date ?? DateTime.now();
  }

  @override
  void dispose() {
    _liters.dispose();
    _km.dispose();
    _station.dispose();
    super.dispose();
  }

  /// A nombre de quién queda: quien se hizo cargo del TUC.
  String _surveyor(TucProvider tp, String actor) {
    final e = widget.existing;
    if (e != null) return e.surveyor;
    final fallback = context.read<SurveyProvider>().surveyor.trim();
    final who =
        tp.responsibleFor(widget.tuc.id, fallback: fallback.isEmpty ? actor : fallback);
    return who;
  }

  String _location(TucProvider tp) {
    final e = widget.existing;
    if (e != null) return e.location;
    return tp.locationFor(widget.tuc.id,
        fallback: context.read<SurveyProvider>().location);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final tp = context.read<TucProvider>();
    final actor = context.read<AuthProvider>().username;
    final km = parseKm(_km.text)!;

    // Avisos de kilometraje (no bloquean).
    final others = tp
        .mileageOf(widget.tuc.id)
        .where((m) => m.id != widget.existing?.id && m.date.isBefore(_date))
        .toList();
    final startKm = tp.latestHandoverOf(widget.tuc.id)?.startKm;
    String? warn;
    if (others.isNotEmpty && km < others.first.km) {
      warn = 'El kilometraje anterior es ${fmtKm(others.first.km)} y estás '
          'cargando ${fmtKm(km)}.';
    } else if (others.isEmpty && startKm != null && km < startKm) {
      warn = 'El kilometraje de inicio es ${fmtKm(startKm)} y estás cargando '
          '${fmtKm(km)}.';
    }
    if (warn != null) {
      final ok = await confirmDialog(context,
          title: 'Kilometraje menor al anterior',
          message: '$warn ¿Guardar igual?',
          confirmLabel: 'Guardar igual');
      if (!ok || !mounted) return;
    }

    // Aviso si con esta carga se supera el tope mensual (no bloquea).
    final limit = tp.monthlyLimitOf(widget.tuc.id);
    final newLiters = parseDecimal(_liters.text)!;
    if (limit != null && limit > 0) {
      final already = tp.fuelMonthTotal(widget.tuc.id, _date,
          excludeId: widget.existing?.id);
      if (already + newLiters > limit) {
        final ok = await confirmDialog(context,
            title: 'Supera el tope mensual',
            message: 'Este mes ya se cargaron ${fmtLiters(already)} de '
                '${fmtLiters(limit)}. Con esta carga serían '
                '${fmtLiters(already + newLiters)}, ${fmtLiters(already + newLiters - limit)} '
                'más que el tope. ¿Guardar igual?',
            confirmLabel: 'Guardar igual');
        if (!ok || !mounted) return;
      }
    }

    setState(() => _saving = true);
    await tp.saveFuel(
      existing: widget.existing,
      tucId: widget.tuc.id,
      date: _date,
      liters: parseDecimal(_liters.text)!,
      km: km,
      station: _station.text,
      surveyor: _surveyor(tp, actor),
      location: _location(tp),
      actor: actor,
    );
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
    final auth = context.watch<AuthProvider>();
    final tp = context.read<TucProvider>();
    final inCharge = tp.openHandoverOf(widget.tuc.id) != null;
    final who = _surveyor(tp, auth.username);
    return SheetFrame(
      title: widget.existing == null
          ? 'Cargar combustible · ${widget.tuc.label}'
          : 'Modificar carga · ${widget.tuc.label}',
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
                controller: _liters,
                autofocus: widget.existing == null,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Cantidad de litros',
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
              TextFormField(
                controller: _km,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Kilómetros',
                  helperText: _kmHint(tp),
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
              TextFormField(
                controller: _station,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Estación de servicio',
                  prefixIcon: const Icon(Icons.local_gas_station),
                  suffixIcon: IconButton(
                    tooltip: 'Elegir de la lista',
                    icon: const Icon(Icons.list_alt),
                    onPressed: () async {
                      final s = await pickStation(context);
                      if (s != null) {
                        setState(() => _station.text = s.displayName);
                      }
                    },
                  ),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Escribí la estación de servicio'
                    : null,
              ),
              const SizedBox(height: 14),
              DateTimeField(
                  value: _date, onChanged: (d) => setState(() => _date = d)),
              const SizedBox(height: 14),
              InputDecorator(
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Registrado a nombre de',
                  helperText: inCharge || widget.existing != null
                      ? 'Quien se hizo cargo del TUC'
                      : 'Nadie se hizo cargo de este TUC todavía '
                          '(pestaña Relevo)',
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                child: Text(who),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String? _kmHint(TucProvider tp) {
    final list = tp.mileageOf(widget.tuc.id);
    if (list.isNotEmpty) return 'Último km registrado: ${fmtKm(list.first.km)}';
    final s = tp.latestHandoverOf(widget.tuc.id)?.startKm;
    return s == null ? null : 'Km de inicio: ${fmtKm(s)}';
  }
}
