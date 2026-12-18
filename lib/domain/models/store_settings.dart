class StoreSettings {
  const StoreSettings({
    this.storeName = 'Lapak Hasil Bumi',
    this.storeAddress = 'Alamat Toko',
    this.storeWhatsapp = '',
    this.printerMac,
    this.printerName,
    this.printerFontSize = 'tall_bold',
    this.transactionsSinceBackup = 0,
  });

  final String storeName;
  final String storeAddress;
  final String storeWhatsapp;
  final String? printerMac;
  final String? printerName;

  /// `'normal_bold'`, `'tall_bold'` (1x2 bold), or `'large_bold'` (2x2 bold)
  final String printerFontSize;
  final int transactionsSinceBackup;

  StoreSettings copyWith({
    String? storeName,
    String? storeAddress,
    String? storeWhatsapp,
    String? printerMac,
    String? printerName,
    String? printerFontSize,
    int? transactionsSinceBackup,
    bool clearPrinter = false,
  }) {
    return StoreSettings(
      storeName: storeName ?? this.storeName,
      storeAddress: storeAddress ?? this.storeAddress,
      storeWhatsapp: storeWhatsapp ?? this.storeWhatsapp,
      printerMac: clearPrinter ? null : (printerMac ?? this.printerMac),
      printerName: clearPrinter ? null : (printerName ?? this.printerName),
      printerFontSize: printerFontSize ?? this.printerFontSize,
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
        'printerFontSize': printerFontSize,
        'transactionsSinceBackup': transactionsSinceBackup,
      };

  factory StoreSettings.fromMap(Map<String, dynamic> map) => StoreSettings(
        storeName: (map['storeName'] as String?) ?? 'Lapak Hasil Bumi',
        storeAddress: (map['storeAddress'] as String?) ?? 'Alamat Toko',
        storeWhatsapp: (map['storeWhatsapp'] as String?) ?? '',
        printerMac: map['printerMac'] as String?,
        printerName: map['printerName'] as String?,
        printerFontSize: (map['printerFontSize'] as String?) ?? 'tall_bold',
        transactionsSinceBackup:
            (map['transactionsSinceBackup'] as num?)?.toInt() ?? 0,
      );
}
