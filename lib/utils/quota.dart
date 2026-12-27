import '../models/fuel_log.dart';

/// Cálculos del cupo mensual de combustible de un TUC. El mes se cuenta
/// por calendario: el día 1 de cada mes vuelve a empezar de cero.

bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

/// Litros cargados en el mes de [month].
double monthTotal(List<FuelLog> logs, DateTime month, {String? excludeId}) {
  var sum = 0.0;
  for (final l in logs) {
    if (l.id == excludeId) continue;
    if (sameMonth(l.date, month)) sum += l.liters;
  }
  return sum;
}

/// Litros por día (clave: el día, sin hora) del mes de [month].
Map<DateTime, double> dailyTotals(List<FuelLog> logs, DateTime month) {
  final out = <DateTime, double>{};
  for (final l in logs) {
    if (!sameMonth(l.date, month)) continue;
    final day = DateTime(l.date.year, l.date.month, l.date.day);
    out[day] = (out[day] ?? 0) + l.liters;
  }
  return out;
}

int daysInMonth(DateTime month) => DateTime(month.year, month.month + 1, 0).day;
