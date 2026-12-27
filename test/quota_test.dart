import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/fuel_log.dart';
import 'package:relevamiento_tuc/models/tuc.dart';
import 'package:relevamiento_tuc/utils/quota.dart';

FuelLog _f(String id, DateTime d, double l) => FuelLog(
    id: id, tucId: 't', date: d, liters: l, surveyor: 'x', location: 'y');

void main() {
  final logs = [
    _f('1', DateTime(2026, 12, 1, 8), 50),
    _f('2', DateTime(2026, 12, 1, 18), 30),
    _f('3', DateTime(2026, 12, 15, 9), 100),
    _f('4', DateTime(2026, 11, 30, 23), 70),
    _f('5', DateTime(2027, 1, 1, 0), 40),
  ];

  test('el mes suma solo lo de ese mes (se renueva el día 1)', () {
    expect(monthTotal(logs, DateTime(2026, 12)), 180);
    expect(monthTotal(logs, DateTime(2026, 11)), 70);
    expect(monthTotal(logs, DateTime(2027, 1)), 40);
  });

  test('al editar una carga no se cuenta dos veces', () {
    expect(monthTotal(logs, DateTime(2026, 12), excludeId: '3'), 80);
  });

  test('agrupa por día', () {
    final d = dailyTotals(logs, DateTime(2026, 12));
    expect(d[DateTime(2026, 12, 1)], 80);
    expect(d[DateTime(2026, 12, 15)], 100);
    expect(d.length, 2);
  });

  test('días del mes', () {
    expect(daysInMonth(DateTime(2026, 2)), 28);
    expect(daysInMonth(DateTime(2028, 2)), 29);
    expect(daysInMonth(DateTime(2026, 12)), 31);
  });

  test('el tope del TUC se guarda y se puede quitar', () {
    final t = Tuc(id: '1', number: '6185', brand: 'IVECO', monthlyLimit: 900);
    expect(Tuc.fromMap(t.toMap()).monthlyLimit, 900);
    expect(t.withLimit(null).monthlyLimit, isNull);
    expect(t.withLimit(500).number, '6185');
  });
}
