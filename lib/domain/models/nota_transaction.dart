import 'nota_item.dart';

class NotaTransaction {
  const NotaTransaction({
    required this.id,
    required this.farmerId,
    required this.farmerName,
    this.farmerWhatsapp = '',
    required this.storeName,
    required this.storeAddress,
    required this.storeWhatsapp,
    required this.dateTime,
    required this.items,
  });

  final String id;
  final String farmerId;
  final String farmerName;
  final String farmerWhatsapp;
  final String storeName;
  final String storeAddress;
  final String storeWhatsapp;
  final DateTime dateTime;
  final List<NotaItem> items;

  double get totalAmount =>
      items.fold<double>(0, (sum, item) => sum + item.subtotal);

  NotaTransaction copyWith({
    String? id,
    String? farmerId,
    String? farmerName,
    String? farmerWhatsapp,
    String? storeName,
    String? storeAddress,
    String? storeWhatsapp,
    DateTime? dateTime,
    List<NotaItem>? items,
  }) {
    return NotaTransaction(
      id: id ?? this.id,
      farmerId: farmerId ?? this.farmerId,
      farmerName: farmerName ?? this.farmerName,
      farmerWhatsapp: farmerWhatsapp ?? this.farmerWhatsapp,
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storeWhatsapp: storeWhatsapp ?? this.storeWhatsapp,
      dateTime: dateTime ?? this.dateTime,
      items: items ?? this.items,
    );
  }
}
