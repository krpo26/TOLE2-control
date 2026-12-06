import '../utils/formatters.dart';

/// Niveles aproximados de combustible que se pueden elegir al tomar o
/// dejar un TUC.
const List<String> kFuelLevels = ['Reserva', '1/4', '1/2', '3/4', 'Lleno'];

/// Texto de combustible aproximado: "1/2 (≈ 30 L)", "≈ 30 L" o "No informado".
String fuelApproxText(String? level, double? liters) {
  final parts = <String>[
    if (level != null && level.isNotEmpty) level,
    if (liters != null) '≈ ${fmtLiters(liters)}',
  ];
  if (parts.isEmpty) return 'No informado';
  if (parts.length == 2) return '${parts[0]} (${parts[1]})';
  return parts.first;
}

/// Un relevo de un TUC: ingreso (alguien se hace cargo del TUC y releva a
/// otra persona) y egreso (deja el TUC). Mientras está abierto
/// ([leftAt] == null) quien se hizo cargo solo puede cargar datos de este
/// TUC. Guarda el kilometraje y el combustible aproximado de inicio.
class Handover {
  final String id;
  final String tucId;
  final DateTime takenAt;
  final String surveyor; // quién releva (se hace cargo)
  final String relievedPerson; // a quién se releva (quien entrega el TUC)
  final String location;
  final int? startKm;
  final String? startFuelLevel;
  final double? startFuelLiters;
  final DateTime? leftAt;
  final int? endKm;
  final String? endFuelLevel;
  final double? endFuelLiters;
  final String? createdBy; // usuario de la app que se hizo cargo
  final String? closedBy; // usuario que cerró el relevo

  Handover({
    required this.id,
    required this.tucId,
    required this.takenAt,
    required this.surveyor,
    required this.relievedPerson,
    required this.location,
    this.startKm,
    this.startFuelLevel,
    this.startFuelLiters,
    this.leftAt,
    this.endKm,
    this.endFuelLevel,
    this.endFuelLiters,
    this.createdBy,
    this.closedBy,
  });

  bool get isOpen => leftAt == null;

  String get startFuelText => fuelApproxText(startFuelLevel, startFuelLiters);
  String get endFuelText => fuelApproxText(endFuelLevel, endFuelLiters);

  Handover closed({
    required DateTime at,
    required String by,
    int? endKm,
    String? endFuelLevel,
    double? endFuelLiters,
  }) =>
      Handover(
        id: id,
        tucId: tucId,
        takenAt: takenAt,
        surveyor: surveyor,
        relievedPerson: relievedPerson,
        location: location,
        startKm: startKm,
        startFuelLevel: startFuelLevel,
        startFuelLiters: startFuelLiters,
        leftAt: at,
        endKm: endKm,
        endFuelLevel: endFuelLevel,
        endFuelLiters: endFuelLiters,
        createdBy: createdBy,
        closedBy: by,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'tuc_id': tucId,
        'taken_at': takenAt.toIso8601String(),
        'surveyor': surveyor,
        'relieved_person': relievedPerson,
        'location': location,
        'start_km': startKm,
        'start_fuel_level': startFuelLevel,
        'start_fuel_liters': startFuelLiters,
        'left_at': leftAt?.toIso8601String(),
        'end_km': endKm,
        'end_fuel_level': endFuelLevel,
        'end_fuel_liters': endFuelLiters,
        'created_by': createdBy,
        'closed_by': closedBy,
      };

  factory Handover.fromMap(Map<String, dynamic> map) => Handover(
        id: map['id'] as String,
        tucId: map['tuc_id'] as String,
        takenAt: DateTime.tryParse(map['taken_at'] as String? ?? '') ??
            DateTime.now(),
        surveyor: (map['surveyor'] as String?) ?? '',
        relievedPerson: (map['relieved_person'] as String?) ?? '',
        location: (map['location'] as String?) ?? '',
        startKm: (map['start_km'] as num?)?.toInt(),
        startFuelLevel: map['start_fuel_level'] as String?,
        startFuelLiters: (map['start_fuel_liters'] as num?)?.toDouble(),
        leftAt: DateTime.tryParse(map['left_at'] as String? ?? ''),
        endKm: (map['end_km'] as num?)?.toInt(),
        endFuelLevel: map['end_fuel_level'] as String?,
        endFuelLiters: (map['end_fuel_liters'] as num?)?.toDouble(),
        createdBy: map['created_by'] as String?,
        closedBy: map['closed_by'] as String?,
      );
}
