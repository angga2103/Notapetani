class Farmer {
  const Farmer({
    required this.id,
    required this.name,
    this.whatsapp = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String whatsapp;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'name': name,
        'name_lower': name.trim().toLowerCase(),
        'whatsapp': whatsapp,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Farmer.fromDbMap(Map<String, dynamic> map) => Farmer(
        id: map['id'] as String,
        name: map['name'] as String,
        whatsapp: (map['whatsapp'] as String?) ?? '',
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
