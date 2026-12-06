import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/novelty.dart';
import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/survey_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/entry_sheet.dart';

/// Pestaña NOVEDADES (detalles u observaciones) de un TUC. Cada novedad
/// queda registrada y se marca como NUEVA o VIEJA.
class NoveltiesTab extends StatefulWidget {
  final Tuc tuc;
  const NoveltiesTab({super.key, required this.tuc});

  @override
  State<NoveltiesTab> createState() => _NoveltiesTabState();
}

enum _Filter { all, fresh, old }

class _NoveltiesTabState extends State<NoveltiesTab> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final tp = context.watch<TucProvider>();
    final auth = context.watch<AuthProvider>();
    final all = tp.noveltiesOf(widget.tuc.id);
    final locked = tp.isLockedFor(widget.tuc.id,
        username: auth.username, isAdmin: auth.isAdmin);
    final canAdd = auth.can(kPermNotesAdd) && !locked;
    final canEdit = auth.can(kPermNotesEdit) && !locked;
    final freshCount = all.where((n) => !n.isRepeat).length;
    final oldCount = all.length - freshCount;
    final shown = all.where((n) {
      switch (_filter) {
        case _Filter.fresh:
          return !n.isRepeat;
        case _Filter.old:
          return n.isRepeat;
        case _Filter.all:
          return true;
      }
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context, null),
              icon: const Icon(Icons.add_comment_outlined),
              label: const Text('Agregar novedad'),
            )
          : null,
      body: all.isEmpty
          ? const EmptyState(
              icon: Icons.notes_outlined,
              message: 'Todavía no hay novedades ni observaciones para este TUC.')
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('Todas (${all.length})'),
                        selected: _filter == _Filter.all,
                        onSelected: (_) =>
                            setState(() => _filter = _Filter.all),
                      ),
                      ChoiceChip(
                        label: Text('Nuevas ($freshCount)'),
                        selected: _filter == _Filter.fresh,
                        onSelected: (_) =>
                            setState(() => _filter = _Filter.fresh),
                      ),
                      ChoiceChip(
                        label: Text('Viejas ($oldCount)'),
                        selected: _filter == _Filter.old,
                        onSelected: (_) =>
                            setState(() => _filter = _Filter.old),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: shown.isEmpty
                      ? const EmptyState(
                          icon: Icons.filter_alt_off_outlined,
                          message: 'No hay novedades en este filtro.')
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                          children: [
                            for (final n in shown)
                              _NoveltyCard(
                                novelty: n,
                                all: all,
                                canEdit: canEdit,
                                onTap: () => canEdit
                                    ? _openForm(context, n)
                                    : showReadOnlyDetail(context,
                                        title: n.isRepeat
                                            ? 'Novedad (VIEJA)'
                                            : 'Novedad (NUEVA)',
                                        lines: [
                                          n.detail,
                                          'Fecha: ${fmtDateTime(n.date)}',
                                          'Relevó: ${n.surveyor}',
                                          'Dónde: ${n.location}',
                                        ]),
                              ),
                          ],
                        ),
                ),
              ],
            ),
    );
  }

  void _openForm(BuildContext context, Novelty? existing) {
    showEntrySheet<void>(
        context, (_) => NoveltyFormSheet(tuc: widget.tuc, existing: existing));
  }
}

class _NoveltyCard extends StatelessWidget {
  final Novelty novelty;
  final List<Novelty> all;
  final bool canEdit;
  final VoidCallback onTap;

  const _NoveltyCard({
    required this.novelty,
    required this.all,
    required this.canEdit,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final n = novelty;
    Novelty? first;
    if (n.firstId != null) {
      for (final o in all) {
        if (o.id == n.firstId) first = o;
      }
    }
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.outline);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  n.isRepeat
                      ? const StatusBadge(
                          label: 'VIEJO',
                          color: kOldColor,
                          icon: Icons.history)
                      : const StatusBadge(
                          label: 'NUEVO',
                          color: kNewColor,
                          icon: Icons.fiber_new),
                  const Spacer(),
                  if (canEdit)
                    Icon(Icons.edit_outlined,
                        size: 18,
                        color: Theme.of(context).colorScheme.outline),
                ],
              ),
              const SizedBox(height: 10),
              Text(n.detail, style: const TextStyle(fontSize: 16)),
              const SizedBox(height: 8),
              if (n.isRepeat)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    first == null
                        ? 'Ya estaba registrado anteriormente.'
                        : 'Ya registrado el ${fmtDateTime(first.date)} por ${first.surveyor}.',
                    style: muted?.copyWith(
                        color: kOldColor, fontWeight: FontWeight.w600),
                  ),
                ),
              MetaLines(
                date: n.date,
                surveyor: n.surveyor,
                location: n.location,
                createdBy: n.createdBy,
                updatedBy: n.updatedBy,
                updatedAt: n.updatedAt,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NoveltyFormSheet extends StatefulWidget {
  final Tuc tuc;
  final Novelty? existing;
  const NoveltyFormSheet({super.key, required this.tuc, this.existing});

  @override
  State<NoveltyFormSheet> createState() => _NoveltyFormSheetState();
}

class _NoveltyFormSheetState extends State<NoveltyFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _detail;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _detail = TextEditingController(text: widget.existing?.detail ?? '');
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final tp = context.read<TucProvider>();
    final survey = context.read<SurveyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final e = widget.existing;
    // Fecha, quien releva y dónde se completan solos: la novedad queda a
    // nombre de quien se hizo cargo del TUC.
    final surveyorFallback =
        survey.surveyor.trim().isEmpty ? auth.username : survey.surveyor;
    final saved = await tp.saveNovelty(
      existing: e,
      tucId: widget.tuc.id,
      date: e?.date ?? DateTime.now(),
      detail: _detail.text,
      surveyor: e?.surveyor ??
          tp.responsibleFor(widget.tuc.id, fallback: surveyorFallback),
      location: e?.location ??
          tp.locationFor(widget.tuc.id, fallback: survey.location),
      actor: auth.username,
    );
    if (!mounted) return;
    if (saved == null) {
      // Otro registro igual se cargó mientras tanto: no se permiten repetidos.
      setState(() => _saving = false);
      messenger.showSnackBar(const SnackBar(
        backgroundColor: kOldColor,
        content: Text('Ya está registrado un detalle igual en este TUC. '
            'No se guardó.'),
      ));
      return;
    }
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(
      backgroundColor: kNewColor,
      content: Text('Novedad registrada'),
    ));
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Eliminar novedad',
        message: '¿Eliminar esta novedad? Esta acción no se puede deshacer.',
        confirmLabel: 'Eliminar',
        destructive: true);
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context
        .read<TucProvider>()
        .deleteNovelty(widget.existing!, actor: actor);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;
    final existingList =
        context.read<TucProvider>().noveltiesOf(widget.tuc.id);
    final isDuplicate = _detail.text.trim().length >= 3 &&
        NoveltyMatcher.findDuplicate(_detail.text, existingList,
                editing: widget.existing) !=
            null;
    final registered =
        existingList.where((n) => n.id != widget.existing?.id).toList();
    final muted = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.outline);
    return SheetFrame(
      title: widget.existing == null
          ? 'Nueva novedad · ${widget.tuc.label}'
          : 'Modificar novedad · ${widget.tuc.label}',
      saving: _saving,
      onSave: isDuplicate ? null : _save,
      onDelete: (widget.existing != null && isAdmin) ? _delete : null,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _detail,
                autofocus: widget.existing == null,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Detalle u observación',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Escribí el detalle'
                    : null,
              ),
              const SizedBox(height: 10),
              _StatusBanner(
                text: _detail.text,
                existing: existingList,
                editing: widget.existing,
              ),
              const SizedBox(height: 14),
              Text('Novedades ya registradas (${registered.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              if (registered.isEmpty)
                Text('Todavía no hay novedades registradas en este TUC.',
                    style: muted)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: registered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final n = registered[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n.detail),
                            Text(fmtDateTime(n.date), style: muted),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Compara en vivo lo que se escribe con las novedades ya cargadas del
/// TUC: si ya existe uno igual o muy parecido avisa y no deja guardar.
class _StatusBanner extends StatelessWidget {
  final String text;
  final List<Novelty> existing;
  final Novelty? editing;

  const _StatusBanner({
    required this.text,
    required this.existing,
    this.editing,
  });

  @override
  Widget build(BuildContext context) {
    if (text.trim().length < 3) {
      return Text(
        'Al escribir el detalle se compara con lo ya cargado de este TUC. '
        'No se permiten detalles repetidos.',
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.outline),
      );
    }
    final match =
        NoveltyMatcher.findDuplicate(text, existing, editing: editing);
    final isDup = match != null;
    final color = isDup ? Theme.of(context).colorScheme.error : kNewColor;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(isDup ? Icons.block : Icons.fiber_new, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isDup ? 'REPETIDO' : 'NUEVO',
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  match != null
                      ? 'Ya está registrado (${fmtDateTime(match.date)}, '
                          'relevó ${match.surveyor}): "${match.detail}". '
                          'No se puede guardar repetido; cambiá el texto o '
                          'cerrá esta ventana.'
                      : 'Este detalle todavía no estaba registrado en este TUC.',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
