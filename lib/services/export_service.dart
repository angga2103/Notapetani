import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/utils/formatters.dart';
import '../domain/models/nota_transaction.dart';
import '../domain/models/store_settings.dart';

class ExportService {
  ExportService._();

  static String buildCsv({
    required StoreSettings store,
    required List<NotaTransaction> transactions,
  }) {
    final buf = StringBuffer();
    buf.writeln('Nama Toko:,"${_csvEscape(store.storeName)}"');
    buf.writeln('Alamat:,"${_csvEscape(store.storeAddress)}"');
    buf.writeln('No. WA:,"${_csvEscape(store.storeWhatsapp)}"');
    buf.writeln('');
    buf.writeln('No. Trx,Nama Petani,Tanggal,Jam,Barang,Qty,Satuan,Harga,Subtotal');

    double grandTotal = 0;
    for (var i = 0; i < transactions.length; i++) {
      final trx = transactions[i];
      final formattedDt = AppFormatters.formatDateTimeNota(trx.dateTime).split(' ');
      final tgl = formattedDt.isNotEmpty ? formattedDt[0] : '';
      final jam = formattedDt.length > 1 ? formattedDt[1] : '';

      for (final item in trx.items) {
        grandTotal += item.subtotal;
        buf.writeln([
          i + 1,
          '"${_csvEscape(trx.farmerName)}"',
          tgl,
          jam,
          '"${_csvEscape(item.name)}"',
          '"${AppFormatters.formatQty(item.qty)}"',
          '"${_csvEscape(item.unit)}"',
          item.price.round(),
          item.subtotal.round(),
        ].join(','));
      }
    }

    buf.writeln('');
    buf.writeln(',,,,,,,GRAND TOTAL,${grandTotal.round()}');
    // UTF-8 BOM for Excel compatibility
    return '\uFEFF${buf.toString()}';
  }

  static Future<void> shareTextFile({
    required String fileName,
    required String content,
    required String subject,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(content, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }

  static String _csvEscape(String input) => input.replaceAll('"', '""');
}
