import 'package:url_launcher/url_launcher.dart';

import '../core/utils/formatters.dart';

class WhatsAppService {
  WhatsAppService._();

  static Future<bool> sendNota({
    required String phone,
    required String notaText,
  }) async {
    final normalized = AppFormatters.normalizeWhatsapp(phone);
    if (normalized.isEmpty) return false;

    final uri = Uri.parse(
      'https://wa.me/$normalized?text=${Uri.encodeComponent(notaText)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
