import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/fuel_log.dart';

void main() {
  test('la carga guarda litros, kilómetros y estación', () {
    final f = FuelLog(
      id: '1',
      tucId: 't',
      date: DateTime(2026, 12, 5, 9),
      liters: 40.5,
      km: 120500,
      station: 'YPF Ruta 9',
      surveyor: 'Juan',
      location: 'Base',
    );
    final back = FuelLog.fromMap(f.toMap());
    expect(back.liters, 40.5);
    expect(back.km, 120500);
    expect(back.station, 'YPF Ruta 9');
    expect(back.surveyor, 'Juan');
  });

  test('las cargas viejas (sin km ni estación) se siguen leyendo', () {
    final back = FuelLog.fromMap({
      'id': '1',
      'tuc_id': 't',
      'date': DateTime(2026, 1, 1).toIso8601String(),
      'liters': 10,
      'surveyor': 'Ana',
      'location': 'Base',
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });
    expect(back.km, isNull);
    expect(back.station, '');
  });
}
