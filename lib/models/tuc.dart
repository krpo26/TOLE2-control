/// Un TUC (vehículo) que se releva. Se muestra como solapa:
/// "TUC 6185 MARCA".
class Tuc {
  final String id;
  final String number;
  final String brand;
  final DateTime createdAt;
  final String? createdBy;

  Tuc({
    required this.id,
    required this.number,
    required this.brand,
    DateTime? createdAt,
    this.createdBy,
  }) : createdAt = createdAt ?? DateTime.now();

  String get label => brand.isEmpty ? 'TUC $number' : 'TUC $number $brand';

  Map<String, dynamic> toMap() => {
        'id': id,
        'number': number,
        'brand': brand,
        'created_at': createdAt.toIso8601String(),
        'created_by': createdBy,
      };

  factory Tuc.fromMap(Map<String, dynamic> map) => Tuc(
        id: map['id'] as String,
        number: map['number'] as String,
        brand: (map['brand'] as String?) ?? '',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ??
            DateTime.now(),
        createdBy: map['created_by'] as String?,
      );
}
