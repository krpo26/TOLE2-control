import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/survey_provider.dart';
import '../providers/tuc_provider.dart';

/// Datos del relevamiento en curso: TUC seleccionado (la solapa activa),
/// nombre de quien releva y dónde se releva. Se proponen en cada carga.
class SurveyHeader extends StatefulWidget {
  const SurveyHeader({super.key});

  @override
  State<SurveyHeader> createState() => _SurveyHeaderState();
}

class _SurveyHeaderState extends State<SurveyHeader> {
  final _surveyorCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  bool _expanded = false;
  bool _synced = false;

  @override
  void dispose() {
    _surveyorCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  void _syncFrom(SurveyProvider s) {
    if (_synced || !s.loaded) return;
    _synced = true;
    _surveyorCtrl.text = s.surveyor;
    _locationCtrl.text = s.location;
    _expanded = s.surveyor.trim().isEmpty || s.location.trim().isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final survey = context.watch<SurveyProvider>();
    final selected = context.watch<TucProvider>().selected;
    // Recién se arma cuando ya se leyeron los datos guardados, así el
    // panel arranca abierto solo si falta completar algo.
    if (!survey.loaded) return const SizedBox.shrink();
    _syncFrom(survey);
    final scheme = Theme.of(context).colorScheme;

    final summary = [
      if (survey.surveyor.trim().isNotEmpty) 'Relevó: ${survey.surveyor}',
      if (survey.location.trim().isNotEmpty) 'Dónde: ${survey.location}',
    ].join('  ·  ');

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: scheme.primaryContainer.withValues(alpha: 0.5),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: _expanded,
          leading: const Icon(Icons.assignment_ind_outlined),
          title: Text(
            selected == null ? 'Relevamiento' : 'Relevando: ${selected.label}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            summary.isEmpty ? 'Completá quién releva y dónde' : summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          children: [
            TextField(
              controller: _surveyorCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                labelText: 'Nombre de quien releva',
                prefixIcon: Icon(Icons.person_outline),
                isDense: true,
              ),
              onChanged: (v) => survey.update(surveyor: v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _locationCtrl,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                labelText: 'Dónde se releva el TUC',
                prefixIcon: Icon(Icons.place_outlined),
                isDense: true,
              ),
              onChanged: (v) => survey.update(location: v),
            ),
          ],
        ),
      ),
    );
  }
}
