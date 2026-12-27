import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/base_check.dart';

BaseCheck _c(String id, DateTime d, String novelty) => BaseCheck(
    id: id, tucId: 't', date: d, km: 100, oil: 'Medio', fuel: 'Lleno', novelty: novelty);

void main() {
  final checks = [
    _c('1', DateTime(2026, 12, 1), 'Pérdida de aceite en el motor'),
    _c('2', DateTime(2026, 12, 5), 'Espejo derecho roto'),
    _c('3', DateTime(2026, 12, 10), 'perdida de aceite en el MOTOR'),
    _c('4', DateTime(2026, 12, 15), ''),
    _c('5', DateTime(2026, 12, 20), 'Pérdida de aceite en el motor'),
  ];

  test('detecta controles anteriores con la misma novedad', () {
    final same = similarNovelties('Pérdida de aceite en el motor', checks);
    expect(same.map((c) => c.id), ['1', '3', '5']);
  });

  test('una novedad nueva no coincide con nada', () {
    expect(similarNovelties('Luz de freno quemada', checks), isEmpty);
    expect(similarNovelties('', checks), isEmpty);
  });

  test('al editar no se cuenta a sí mismo', () {
    final same = similarNovelties('Pérdida de aceite en el motor', checks,
        excludeId: '1');
    expect(same.map((c) => c.id), ['3', '5']);
  });

  test('lista las novedades que se repiten', () {
    final r = repeatedNovelties(checks);
    expect(r.length, 1);
    expect(r.first.count, 3);
    expect(r.first.last, DateTime(2026, 12, 20));
  });

  test('niveles de aceite y combustible', () {
    expect(kOilLevels, ['Máximo', 'Medio', 'Regular', 'Mínimo']);
    expect(kBaseFuelLevels, ['Lleno', '3/4', 'Medio', '1/4', 'Mínimo']);
  });

  test('ida y vuelta por el mapa', () {
    final back = BaseCheck.fromMap(checks.first.toMap());
    expect(back.oil, 'Medio');
    expect(back.novelty, 'Pérdida de aceite en el motor');
  });
}
