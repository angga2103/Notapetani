class NotaItem {
  const NotaItem({
    required this.id,
    required this.name,
    required this.qty,
    required this.unit,
    required this.price,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final double qty;
  final String unit;
  final double price;
  final int sortOrder;

  double get subtotal => qty * price;

  NotaItem copyWith({
    String? id,
    String? name,
    double? qty,
    String? unit,
    double? price,
    int? sortOrder,
  }) {
    return NotaItem(
      id: id ?? this.id,
      name: name ?? this.name,
      qty: qty ?? this.qty,
      unit: unit ?? this.unit,
      price: price ?? this.price,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toDbMap(String transactionId) => {
        'id': id,
        'transaction_id': transactionId,
        'name': name,
        'qty': qty,
        'unit': unit,
        'price': price,
        'subtotal': subtotal,
        'sort_order': sortOrder,
      };

  factory NotaItem.fromDbMap(Map<String, dynamic> map) => NotaItem(
        id: map['id'] as String,
        name: map['name'] as String,
        qty: (map['qty'] as num).toDouble(),
        unit: (map['unit'] as String?) ?? 'Kg',
        price: (map['price'] as num).toDouble(),
        sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      );
}
