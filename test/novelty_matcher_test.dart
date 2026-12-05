import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/novelty.dart';

Novelty _n(String id, String detail, DateTime created) => Novelty(
      id: id,
      tucId: 't',
      date: created,
      detail: detail,
      surveyor: 'Juan',
      location: 'Base',
      createdAt: created,
    );

void main() {
  final base = DateTime(2026, 1, 1);

  test('detalle igual sin tildes ni mayúsculas es VIEJO', () {
    final existing = [_n('1', 'Pérdida de aceite en el motor', base)];
    final m = NoveltyMatcher.findSimilar('perdida de ACEITE en el motor.', existing);
    expect(m?.id, '1');
  });

  test('detalle distinto es NUEVO', () {
    final existing = [_n('1', 'Pérdida de aceite en el motor', base)];
    expect(NoveltyMatcher.findSimilar('Rotura de espejo derecho', existing), isNull);
  });

  test('sin novedades previas es NUEVO', () {
    expect(NoveltyMatcher.findSimilar('Luz de freno quemada', []), isNull);
  });

  test('al editar no se compara contra sí misma', () {
    final existing = [_n('1', 'Luz de freno quemada', base)];
    expect(
        NoveltyMatcher.findSimilar('Luz de freno quemada', existing,
            excludeId: '1'),
        isNull);
  });
}
