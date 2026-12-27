import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../utils/formatters.dart';
import '../../utils/quota.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';

const List<String> _kMonths = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];
const List<String> _kDays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

String _monthName(DateTime m) => '${_kMonths[m.month - 1]} ${m.year}';

/// Pestaña CUPO: suma lo que se cargó de combustible a este TUC día por
/// día, lo compara con el tope mensual que fija el administrador y se
/// renueva solo el día 1 de cada mes.
class QuotaTab extends StatefulWidget {
  final Tuc tuc;
  const QuotaTab({super.key, required this.tuc});

  @override
  State<QuotaTab> createState() => _QuotaTabState();
}

class _QuotaTabState extends State<QuotaTab> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month);
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final now = DateTime.now();
    final isCurrent = sameMonth(_month, now);
    final limit = tp.monthlyLimitOf(widget.tuc.id);
    final double cap = (limit != null && limit > 0) ? limit : 0;
    final hasLimit = cap > 0;

    final logs = tp.fuelOf(widget.tuc.id);
    final total = monthTotal(logs, _month);
    final perDay = dailyTotals(logs, _month);
    final days = perDay.keys.toList()..sort(); // de menor a mayor

    // Acumulado día por día.
    final accumulated = <DateTime, double>{};
    var run = 0.0;
    for (final d in days) {
      run += perDay[d]!;
      accumulated[d] = run;
    }

    final scheme = Theme.of(context).colorScheme;
    final percent = hasLimit ? total / cap : null;
    final Color barColor;
    if (percent == null) {
      barColor = scheme.primary;
    } else if (percent > 1) {
      barColor = scheme.error;
    } else if (percent >= 0.8) {
      barColor = Colors.orange.shade800;
    } else {
      barColor = Colors.green.shade700;
    }

    final elapsed = isCurrent ? now.day : daysInMonth(_month);
    final avg = elapsed == 0 ? 0.0 : total / elapsed;
    final projection = avg * daysInMonth(_month);
    final nextMonth = DateTime(_month.year, _month.month + 1);
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: scheme.outline);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
                tooltip: 'Mes anterior',
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left)),
            Text(_monthName(_month),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            IconButton(
                tooltip: 'Mes siguiente',
                onPressed: isCurrent ? null : () => _shift(1),
                icon: const Icon(Icons.chevron_right)),
          ],
        ),
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: barColor, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Combustible cargado en el mes',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  hasLimit
                      ? '${fmtLiters(total)} de ${fmtLiters(cap)}'
                      : fmtLiters(total),
                  style: TextStyle(
                      fontSize: 26, fontWeight: FontWeight.bold, color: barColor),
                ),
                if (hasLimit) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 12,
                      value: (total / cap).clamp(0.0, 1.0),
                      color: barColor,
                      backgroundColor: barColor.withValues(alpha: 0.18),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    total > cap
                        ? 'Superó el tope por ${fmtLiters(total - cap)}'
                        : 'Quedan ${fmtLiters(cap - total)} '
                            '(${(percent! * 100).toStringAsFixed(0)}% usado)',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: total > cap ? scheme.error : null),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Text(
                      auth.isAdmin
                          ? 'Este TUC no tiene tope mensual. Definilo abajo.'
                          : 'Este TUC no tiene tope mensual definido.',
                      style: muted),
                ],
                if (isCurrent) ...[
                  const SizedBox(height: 6),
                  Text(
                      'Se renueva el 1 de ${_kMonths[nextMonth.month - 1].toLowerCase()}.',
                      style: muted),
                ],
              ],
            ),
          ),
        ),
        if (auth.isAdmin)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FilledButton.tonalIcon(
              onPressed: () => showEntrySheet<void>(
                  context, (_) => QuotaLimitSheet(tuc: widget.tuc)),
              icon: const Icon(Icons.tune),
              label: Text(hasLimit
                  ? 'Cambiar tope mensual'
                  : 'Definir tope mensual'),
            ),
          ),
        if (total > 0)
          Row(
            children: [
              Expanded(
                  child: _MiniCard(
                      title: 'Promedio por día', value: fmtLiters(avg))),
              if (isCurrent) ...[
                const SizedBox(width: 8),
                Expanded(
                    child: _MiniCard(
                        title: 'Proyección del mes',
                        value: fmtLiters(projection),
                        warn: hasLimit && projection > cap)),
              ],
            ],
          ),
        const SizedBox(height: 12),
        Text('Cargas por día',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        if (days.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: EmptyState(
                icon: Icons.local_gas_station_outlined,
                message: 'No hay cargas en este mes.'),
          )
        else
          for (final d in days.reversed)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                    child: Text('${d.day}',
                        style: const TextStyle(fontWeight: FontWeight.bold))),
                title: Text(
                    '${_kDays[d.weekday - 1]} ${d.day.toString().padLeft(2, '0')}/'
                    '${d.month.toString().padLeft(2, '0')}'),
                subtitle: Text(
                    '${logs.where((l) => sameMonth(l.date, _month) && l.date.day == d.day).length} carga(s)'),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(fmtLiters(perDay[d]!),
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    Text('Acum. ${fmtLiters(accumulated[d]!)}', style: muted),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _MiniCard extends StatelessWidget {
  final String title;
  final String value;
  final bool warn;
  const _MiniCard({required this.title, required this.value, this.warn = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: warn ? scheme.errorContainer : scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 2),
            Text(value,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

/// El administrador define el tope mensual (litros) de este TUC o de todos.
class QuotaLimitSheet extends StatefulWidget {
  final Tuc tuc;
  const QuotaLimitSheet({super.key, required this.tuc});

  @override
  State<QuotaLimitSheet> createState() => _QuotaLimitSheetState();
}

class _QuotaLimitSheetState extends State<QuotaLimitSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limit;
  bool _all = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = context.read<TucProvider>().monthlyLimitOf(widget.tuc.id);
    _limit = TextEditingController(
        text: current == null ? '' : current.toString().replaceAll('.0', ''));
  }

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final actor = context.read<AuthProvider>().username;
    final text = _limit.text.trim();
    await context.read<TucProvider>().setMonthlyLimit(
          tuc: widget.tuc,
          limit: text.isEmpty ? null : parseDecimal(text),
          applyToAll: _all,
          actor: actor,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: 'Tope mensual · ${widget.tuc.label}',
      saving: _saving,
      onSave: _save,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                  'Máximo de litros que se pueden cargar por mes. Se renueva '
                  'solo el día 1 de cada mes. Dejalo vacío para no poner tope.'),
              const SizedBox(height: 14),
              TextFormField(
                controller: _limit,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Tope mensual (litros)',
                  hintText: 'Ej.: 900',
                  prefixIcon: Icon(Icons.local_gas_station_outlined),
                  suffixText: 'L',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = parseDecimal(v);
                  if (n == null || n <= 0) return 'Ingresá una cantidad válida';
                  if (n > 100000) return 'La cantidad parece demasiado alta';
                  return null;
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Aplicar a todos los TUC'),
                value: _all,
                onChanged: (v) => setState(() => _all = v ?? false),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
