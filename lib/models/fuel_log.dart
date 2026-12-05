/// Una carga de combustible de un TUC.
class FuelLog {
  final String id;
  final String tucId;
  final DateTime date;
  final double liters; // cantidad que se carga
  final String surveyor; // quién releva
  final String location; // dónde se releva el TUC
  final String? createdBy; // usuario que cargó el dato
  final DateTime createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  FuelLog({
    required this.id,
    required this.tucId,
    required this.date,
    required this.liters,
    required this.surveyor,
    required this.location,
    this.createdBy,
    DateTime? createdAt,
    this.updatedBy,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'tuc_id': tucId,
        'date': date.toIso8601String(),
        'liters': liters,
        'surveyor': surveyor,
        'location': location,
        'created_by': createdBy,
        'created_at': createdAt.toIso8601String(),
        'updated_by': updatedBy,
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory FuelLog.fromMap(Map<String, dynamic> map) => FuelLog(
        id: map['id'] as String,
        tucId: map['tuc_id'] as String,
        date: DateTime.parse(map['date'] as String),
        liters: (map['liters'] as num).toDouble(),
        surveyor: (map['surveyor'] as String?) ?? '',
        location: (map['location'] as String?) ?? '',
        createdBy: map['created_by'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedBy: map['updated_by'] as String?,
        updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
      );
}
