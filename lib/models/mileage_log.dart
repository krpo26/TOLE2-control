/// Un registro de kilometraje de un TUC.
class MileageLog {
  final String id;
  final String tucId;
  final DateTime date;
  final int km;
  final String surveyor;
  final String location;
  final String? createdBy;
  final DateTime createdAt;
  final String? updatedBy;
  final DateTime? updatedAt;

  MileageLog({
    required this.id,
    required this.tucId,
    required this.date,
    required this.km,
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
        'km': km,
        'surveyor': surveyor,
        'location': location,
        'created_by': createdBy,
        'created_at': createdAt.toIso8601String(),
        'updated_by': updatedBy,
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory MileageLog.fromMap(Map<String, dynamic> map) => MileageLog(
        id: map['id'] as String,
        tucId: map['tuc_id'] as String,
        date: DateTime.parse(map['date'] as String),
        km: (map['km'] as num).toInt(),
        surveyor: (map['surveyor'] as String?) ?? '',
        location: (map['location'] as String?) ?? '',
        createdBy: map['created_by'] as String?,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        updatedBy: map['updated_by'] as String?,
        updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? ''),
      );
}
