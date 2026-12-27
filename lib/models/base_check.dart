import 'novelty.dart';

/// Niveles de aceite, del más lleno al más vacío.
const List<String> kOilLevels = ['Máximo', 'Medio', 'Regular', 'Mínimo'];

/// Niveles de combustible, del más lleno al más vacío.
const List<String> kBaseFuelLevels = ['Lleno', '3/4', 'Medio', '1/4', 'Mínimo'];

/// Control de un TUC que está en base: kilometraje, nivel de aceite, nivel
/// de combustible y una novedad (opcional). Las novedades quedan
/// registradas para ver si se repiten.
class BaseCheck {
  final String id;
  final String tucId;
  final DateTime date;
  final int km;
  final String oil; // uno de kOilLevels
  final String fuel; // uno de kBaseFuelLevels
  final String novelty; // '' = sin novedades
  final String? createdBy;
  final DateTime createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  BaseCheck({
    required this.id,
    required this.tucId,
    required this.date,
    required this.km,
    required this.oil,
    required this.fuel,
    this.novelty = '',
    this.createdBy,
    DateTime? createdAt,
    this.updatedBy,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get hasNovelty => novelty.trim().isNotEmpty;

  Map<String, dynamic> toMap() => {
        'id': id,
        'tuc_id': tucId,
        'date': date.toIso8601String(),
        'km': km,
        'oil': oil,
        'fuel': fuel,
        'novelty': novelty,
        'created_by': createdBy,
        'created_at': createdAt.toIso8601String(),
        'updated_by': updatedBy,
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory BaseCheck.fromMap(Map<String, dynamic> map) => BaseCheck(
        id: map['id'] as String,
        tucId: map['tuc_id'] as String,
        date: DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
        km: (map['km'] as num).toInt(),
        oil: (map['oil'] as String?) ?? '',
        fuel: (map['fuel'] as String?) ?? '',
        novelty: (map['novelty'] as String?) ?? '',
        createdBy: map['created_by'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedBy: map['updated_by'] as String?,
        updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
      );
}

/// Controles anteriores (excepto [excludeId]) cuya novedad es igual o muy
/// parecida a [text]. Sirve para ver si una novedad se repite.
List<BaseCheck> similarNovelties(String text, List<BaseCheck> checks,
    {String? excludeId}) {
  if (text.trim().isEmpty) return const [];
  return [
    for (final c in checks)
      if (c.id != excludeId &&
          c.hasNovelty &&
          NoveltyMatcher.isSimilar(text, c.novelty))
        c,
  ];
}

/// Una novedad que aparece en más de un control.
class RepeatedNovelty {
  final String text; // el texto de la primera vez
  final int count;
  final DateTime last;
  RepeatedNovelty(this.text, this.count, this.last);
}

/// Agrupa las novedades parecidas y devuelve las que se repiten (2 o más
/// controles), las más repetidas primero.
List<RepeatedNovelty> repeatedNovelties(List<BaseCheck> checks) {
  final sorted = checks.where((c) => c.hasNovelty).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final groups = <List<BaseCheck>>[];
  for (final c in sorted) {
    List<BaseCheck>? home;
    for (final g in groups) {
      if (NoveltyMatcher.isSimilar(g.first.novelty, c.novelty)) {
        home = g;
        break;
      }
    }
    if (home == null) {
      groups.add([c]);
    } else {
      home.add(c);
    }
  }
  final out = [
    for (final g in groups)
      if (g.length >= 2) RepeatedNovelty(g.first.novelty, g.length, g.last.date),
  ]..sort((a, b) => b.count.compareTo(a.count));
  return out;
}
