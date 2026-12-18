import 'package:flutter_test/flutter_test.dart';
import 'package:nota_petani/core/utils/formatters.dart';
import 'package:nota_petani/domain/models/nota_item.dart';
import 'package:nota_petani/domain/services/receipt_formatter.dart';

void main() {
  group('AppFormatters', () {
    test('parseQty handles both dot and comma decimals safely', () {
      expect(AppFormatters.parseQty('12.5'), 12.5);
      expect(AppFormatters.parseQty('12,5'), 12.5);
      expect(AppFormatters.parseQty('1.250,5'), 1250.5);
      expect(AppFormatters.parseQty('10'), 10.0);
    });

    test('parsePrice handles Indonesian thousand separators', () {
      expect(AppFormatters.parsePrice('15.000'), 15000);
      expect(AppFormatters.parsePrice('1.500.000'), 1500000);
      expect(AppFormatters.parsePrice('25000'), 25000);
    });
  });

  group('ReceiptFormatter', () {
    test('groups items case-insensitively in both summary and Keterangan item', () {
      final text = ReceiptFormatter.formatThermalText(
        storeName: 'Lapak Maju',
        storeAddress: 'Jl. Tani 1',
        storeWhatsapp: '08123456789',
        farmerName: 'Pak Budi',
        dateTime: DateTime(2026, 12, 18, 10, 30),
        items: const [
          NotaItem(id: '1', name: 'Cabe', qty: 12.5, unit: 'Kg', price: 20000),
          NotaItem(id: '2', name: 'cabe', qty: 10, unit: 'Kg', price: 20000),
        ],
      );

      expect(text.contains('22,5 Kg x 20.000'), isTrue);
      expect(text.contains('Cabe (2) : 12,5 + 10'), isTrue);
      expect(text.contains('Jumlah item : 2'), isTrue);
    });

    test('separates same commodity with different prices and labels Keterangan item', () {
      final text = ReceiptFormatter.formatThermalText(
        storeName: 'Lapak Maju',
        storeAddress: 'Jl. Tani 1',
        storeWhatsapp: '08123456789',
        farmerName: 'Pak Budi',
        dateTime: DateTime(2026, 12, 18, 10, 30),
        items: const [
          NotaItem(id: '1', name: 'Timun', qty: 10, unit: 'Kg', price: 5000),
          NotaItem(id: '2', name: 'Timun', qty: 20, unit: 'Kg', price: 4000),
          NotaItem(id: '3', name: 'Timun', qty: 30, unit: 'Kg', price: 3500),
        ],
      );

      expect(text.contains('10 Kg x 5.000'), isTrue);
      expect(text.contains('20 Kg x 4.000'), isTrue);
      expect(text.contains('30 Kg x 3.500'), isTrue);
      expect(text.contains('Timun (@5.000) : 10'), isTrue);
      expect(text.contains('Timun (@4.000) : 20'), isTrue);
      expect(text.contains('Timun (@3.500) : 30'), isTrue);
      expect(text.contains('Rp235.000'), isTrue);
    });
  });
}
