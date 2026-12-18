import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _idNumber = NumberFormat('#,##0', 'id_ID');

  static String rupiah(num value, {bool withPrefix = true}) {
    final rounded = value.round();
    final formatted = _idNumber.format(rounded);
    return withPrefix ? 'Rp $formatted' : formatted;
  }

  static String rupiahCompact(num value) {
    final absVal = value.abs();
    if (absVal >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)}M';
    }
    if (absVal >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}Jt';
    }
    if (absVal >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}Rb';
    }
    return value.round().toString();
  }

  static String formatQty(double qty) {
    if (qty % 1 == 0) {
      return qty.toInt().toString();
    }
    return qty
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '')
        .replaceAll('.', ',');
  }

  /// Safely parses decimal quantities where users may type either `.` or `,`
  /// (fixing the old `12.5 -> 125` bug).
  static double parseQty(String raw) {
    final s = raw.trim().replaceAll(' ', '');
    if (s.isEmpty) return 0;
    if (s.contains(',') && s.contains('.')) {
      // Assume dot is thousand separator and comma is decimal (e.g. 1.250,5)
      return double.tryParse(s.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
    }
    if (s.contains(',')) {
      return double.tryParse(s.replaceAll(',', '.')) ?? 0;
    }
    // Single dot like "12.5" -> decimal! Multiple dots -> strip dots.
    final dotCount = '.'.allMatches(s).length;
    if (dotCount > 1) {
      return double.tryParse(s.replaceAll('.', '')) ?? 0;
    }
    return double.tryParse(s) ?? 0;
  }

  /// Safely parses price inputs (handles thousand separators like `15.000` or `15000`).
  static double parsePrice(String raw) {
    final s = raw.trim().replaceAll(' ', '').replaceAll('Rp', '').replaceAll('rp', '');
    if (s.isEmpty) return 0;
    if (s.contains(',') && s.contains('.')) {
      return double.tryParse(s.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
    }
    if (s.contains(',')) {
      return double.tryParse(s.replaceAll(',', '.')) ?? 0;
    }
    // If format matches Indonesian thousands e.g. "15.000" or "1.500.000"
    if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
      return double.tryParse(s.replaceAll('.', '')) ?? 0;
    }
    return double.tryParse(s) ?? 0;
  }

  /// Local YYYY-MM-DD key (fixes the UTC vs WIB/WITA/WIT mismatch bug).
  static String localDateKey(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String localMonthKey(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static String formatDateTimeNota(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $hh:$mm';
  }

  static String formatDateShort(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    return '$d/$m/$y';
  }

  static String normalizeWhatsapp(String phone) {
    var clean = phone.trim().replaceAll(RegExp(r'[\s\-\(\)\+]'), '');
    if (clean.isEmpty) return '';
    if (clean.startsWith('0')) {
      clean = '62${clean.substring(1)}';
    } else if (!clean.startsWith('62')) {
      clean = '62$clean';
    }
    return clean;
  }
}
