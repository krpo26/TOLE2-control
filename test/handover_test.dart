import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/handover.dart';

void main() {
  test('relevo abierto guarda km y combustible de inicio', () {
    final h = Handover(
      id: '1',
      tucId: 't',
      takenAt: DateTime(2026, 12, 5, 8),
      surveyor: 'Juan',
      relievedPerson: 'Pedro',
      location: 'Base',
      startKm: 120500,
      startFuelLevel: '1/2',
      startFuelLiters: 30,
      createdBy: 'juan',
    );
    expect(h.isOpen, isTrue);
    expect(h.startKm, 120500);
    expect(h.startFuelText, '1/2 (≈ 30 L)');
  });

  test('dejar el TUC cierra el relevo y conserva los datos de inicio', () {
    final h = Handover(
      id: '1',
      tucId: 't',
      takenAt: DateTime(2026, 12, 5, 8),
      surveyor: 'Juan',
      relievedPerson: 'Pedro',
      location: 'Base',
      startKm: 100,
      createdBy: 'juan',
    );
    final c = h.closed(at: DateTime(2026, 12, 5, 16), by: 'juan', endKm: 180);
    expect(c.isOpen, isFalse);
    expect(c.startKm, 100);
    expect(c.endKm, 180);
    expect(c.closedBy, 'juan');
  });

  test('ida y vuelta por el mapa de SQLite', () {
    final h = Handover(
      id: '1',
      tucId: 't',
      takenAt: DateTime(2026, 12, 5, 8),
      surveyor: 'Juan',
      relievedPerson: 'Pedro',
      location: 'Base',
      startKm: 10,
      startFuelLevel: 'Lleno',
    );
    final back = Handover.fromMap(h.toMap());
    expect(back.relievedPerson, 'Pedro');
    expect(back.startFuelLevel, 'Lleno');
    expect(back.startFuelLiters, isNull);
    expect(back.leftAt, isNull);
  });

  test('combustible sin datos dice no informado', () {
    expect(fuelApproxText(null, null), 'No informado');
  });
}
