class StoreSettings {
  const StoreSettings({
    this.storeName = 'Lapak Hasil Bumi',
    this.storeAddress = 'Alamat Toko',
    this.storeWhatsapp = '',
    this.printerMac,
    this.printerName,
    this.transactionsSinceBackup = 0,
  });

  final String storeName;
  final String storeAddress;
  final String storeWhatsapp;
  final String? printerMac;
  final String? printerName;
  final int transactionsSinceBackup;

  StoreSettings copyWith({
    String? storeName,
    String? storeAddress,
    String? storeWhatsapp,
    String? printerMac,
    String? printerName,
    int? transactionsSinceBackup,
    bool clearPrinter = false,
  }) {
    return StoreSettings(
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storeWhatsapp: storeWhatsapp ?? this.storeWhatsapp,
      printerMac: clearPrinter ? null : (printerMac ?? this.printerMac),
      printerName: clearPrinter ? null : (printerName ?? this.printerName),
      transactionsSinceBackup:
          transactionsSinceBackup ?? this.transactionsSinceBackup,
    );
  }

  Map<String, dynamic> toMap() => {
        'storeName': storeName,
        'storeAddress': storeAddress,
        'storeWhatsapp': storeWhatsapp,
        'printerMac': printerMac,
        'printerName': printerName,
        'transactionsSinceBackup': transactionsSinceBackup,
      };

  factory StoreSettings.fromMap(Map<String, dynamic> map) => StoreSettings(
        storeName: (map['storeName'] as String?) ?? 'Lapak Hasil Bumi',
        storeAddress: (map['storeAddress'] as String?) ?? 'Alamat Toko',
        storeWhatsapp: (map['storeWhatsapp'] as String?) ?? '',
        printerMac: map['printerMac'] as String?,
        printerName: map['printerName'] as String?,
        transactionsSinceBackup:
            (map['transactionsSinceBackup'] as num?)?.toInt() ?? 0,
      );
}
