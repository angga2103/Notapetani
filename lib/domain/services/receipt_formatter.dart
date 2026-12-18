import '../../core/utils/formatters.dart';
import '../models/nota_item.dart';
import '../models/nota_transaction.dart';

class _GroupedItem {
  _GroupedItem({
    required this.displayName,
    required this.unit,
    required this.price,
  });

  final String displayName;
  final String unit;
  final double price;
  double totalQty = 0;
  double totalAmount = 0;
}

class ReceiptFormatter {
  ReceiptFormatter._();

  static const int lineWidth = 32;

  static int widthForFontSize(String printerFontSize) =>
      printerFontSize == 'large_bold' ? 16 : lineWidth;

  static String padBoth(String left, String right, {int width = lineWidth}) {
    final remaining = width - (left.length + right.length);
    if (remaining >= 1) {
      return '$left${' ' * remaining}$right';
    }
    return '$left\n${right.padLeft(width)}';
  }

  static List<String> wrapLine(String text, {int width = lineWidth}) {
    if (text.length <= width) return [text];
    final lines = <String>[];
    var current = text;
    while (current.length > width) {
      var breakPoint = current.lastIndexOf(' ', width);
      if (breakPoint <= 0) breakPoint = width;
      lines.add(current.substring(0, breakPoint));
      current = '  ${current.substring(breakPoint).trimLeft()}';
    }
    if (current.trim().isNotEmpty) {
      lines.add(current);
    }
    return lines;
  }

  /// Generates thermal receipt text.
  /// Groups identical `(name, unit, price)` in main lines, and in `Keterangan item:`
  /// automatically shows per-price breakdown if the same commodity has multiple prices.
  static String formatThermalText({
    required String storeName,
    required String storeAddress,
    required String storeWhatsapp,
    required String farmerName,
    required DateTime dateTime,
    required List<NotaItem> items,
    int width = lineWidth,
  }) {
    final buf = StringBuffer();
    final cleanStore =
        storeName.trim().isEmpty ? 'Lapak Hasil Bumi' : storeName.trim();
    buf.writeln(cleanStore);

    final addr = storeAddress.trim();
    final wa = storeWhatsapp.trim();
    if (addr.isNotEmpty && wa.isNotEmpty) {
      for (final line in wrapLine('$addr | Wa:$wa', width: width)) {
        buf.writeln(line);
      }
    } else if (addr.isNotEmpty) {
      for (final line in wrapLine(addr, width: width)) {
        buf.writeln(line);
      }
    } else if (wa.isNotEmpty) {
      buf.writeln('Wa:$wa');
    }

    final tglStr = AppFormatters.formatDateTimeNota(dateTime);
    final headerMeta =
        farmerName.trim().isNotEmpty ? '${farmerName.trim()} | $tglStr' : tglStr;
    for (final line in wrapLine(headerMeta, width: width)) {
      buf.writeln(line);
    }
    buf.writeln('=' * width);

    final grouped = <String, _GroupedItem>{};
    final detailOrder = <String>[];
    final detailDisplayNames = <String, String>{};
    // Map<normName, Map<roundedPrice, List<qtyStr>>>
    final detailByPrice = <String, Map<int, List<String>>>{};

    var validWeighingCount = 0;
    double grandTotal = 0;

    for (final item in items) {
      final name = item.name.trim();
      if (name.isEmpty || item.qty <= 0) continue;

      validWeighingCount++;
      final unit = item.unit.trim().isEmpty ? 'Kg' : item.unit.trim();
      final normName = name.toLowerCase();
      final priceInt = item.price.round();

      if (!detailDisplayNames.containsKey(normName)) {
        detailDisplayNames[normName] = name;
        detailOrder.add(normName);
        detailByPrice[normName] = {};
      }
      detailByPrice[normName]!
          .putIfAbsent(priceInt, () => [])
          .add(AppFormatters.formatQty(item.qty));

      final key = '$normName|${unit.toLowerCase()}|$priceInt';
      final group = grouped.putIfAbsent(
        key,
        () => _GroupedItem(
          displayName: name,
          unit: unit,
          price: item.price,
        ),
      );
      group.totalQty += item.qty;
      group.totalAmount += item.subtotal;
      grandTotal += item.subtotal;
    }

    for (final g in grouped.values) {
      final qtyStr = AppFormatters.formatQty(g.totalQty);
      if (g.price > 0) {
        buf.writeln(g.displayName);
        final left =
            '$qtyStr ${g.unit} x ${AppFormatters.rupiah(g.price, withPrefix: false)}';
        final right = AppFormatters.rupiah(g.totalAmount, withPrefix: false);
        buf.writeln(padBoth(left, right, width: width));
      } else {
        buf.writeln(padBoth(g.displayName, '$qtyStr ${g.unit}', width: width));
      }
    }

    buf.writeln('=' * width);
    if (grandTotal > 0) {
      buf.writeln(
        padBoth(
          'Total:',
          AppFormatters.rupiah(grandTotal, withPrefix: true).replaceAll(' ', ''),
          width: width,
        ),
      );
    }

    if (detailOrder.isNotEmpty) {
      buf.writeln('');
      buf.writeln('Keterangan item:');
      for (final normName in detailOrder) {
        final display = detailDisplayNames[normName]!;
        final priceMap = detailByPrice[normName]!;
        if (priceMap.length <= 1) {
          final qtys = priceMap.values.first;
          final fullLine = '$display (${qtys.length}) : ${qtys.join(' + ')}';
          for (final line in wrapLine(fullLine, width: width)) {
            buf.writeln(line);
          }
        } else {
          for (final entry in priceMap.entries) {
            final priceLabel = entry.key > 0
                ? '@${AppFormatters.rupiah(entry.key, withPrefix: false)}'
                : 'Tanpa Harga';
            final fullLine =
                '$display ($priceLabel) : ${entry.value.join(' + ')}';
            for (final line in wrapLine(fullLine, width: width)) {
              buf.writeln(line);
            }
          }
        }
      }
    }

    buf.writeln('');
    buf.write('Jumlah item : $validWeighingCount');
    return buf.toString();
  }

  static String formatFromTransaction(
    NotaTransaction trx, {
    int width = lineWidth,
  }) {
    return formatThermalText(
      storeName: trx.storeName,
      storeAddress: trx.storeAddress,
      storeWhatsapp: trx.storeWhatsapp,
      farmerName: trx.farmerName,
      dateTime: trx.dateTime,
      items: trx.items,
      width: width,
    );
  }
}
