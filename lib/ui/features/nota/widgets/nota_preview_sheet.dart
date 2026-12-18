import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/utils/snackbar_helper.dart';
import '../../../../domain/models/store_settings.dart';
import '../../../../services/bluetooth_printer_service.dart';
import '../../../../services/whatsapp_service.dart';

class NotaPreviewSheet extends StatelessWidget {
  const NotaPreviewSheet({
    super.key,
    required this.notaText,
    required this.farmerWhatsapp,
    required this.settings,
  });

  final String notaText;
  final String farmerWhatsapp;
  final StoreSettings settings;

  static Future<void> show(
    BuildContext context, {
    required String notaText,
    required String farmerWhatsapp,
    required StoreSettings settings,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => NotaPreviewSheet(
        notaText: notaText,
        farmerWhatsapp: farmerWhatsapp,
        settings: settings,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final printer = context.watch<BluetoothPrinterService>();

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Icon(Icons.receipt_long_rounded, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pratinjau Nota (58mm)',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 340),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: SelectableText(
                        notaText,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: Color(0xFF1F2937),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.2)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: notaText));
                        if (context.mounted) {
                          SnackbarHelper.showSuccess(
                            context,
                            'Nota disalin ke clipboard!',
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Salin'),
                    ),
                  ),
                  if (farmerWhatsapp.trim().isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                        ),
                        onPressed: () async {
                          final ok = await WhatsAppService.sendNota(
                            phone: farmerWhatsapp,
                            notaText: notaText,
                          );
                          if (!ok && context.mounted) {
                            SnackbarHelper.showWarning(
                              context,
                              'WhatsApp tidak dapat dibuka.',
                            );
                          }
                        },
                        icon: const Icon(Icons.chat_rounded, size: 18),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: printer.isBusy
                          ? null
                          : () async {
                              try {
                                await printer.printRawReceiptText(
                                  notaText,
                                  fallbackMac: settings.printerMac,
                                  fallbackName: settings.printerName,
                                  printerFontSize: settings.printerFontSize,
                                );
                                if (context.mounted) {
                                  SnackbarHelper.showSuccess(
                                    context,
                                    'Berhasil dicetak ke printer thermal!',
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  SnackbarHelper.showError(
                                    context,
                                    e.toString().replaceFirst('Bad state: ', ''),
                                  );
                                }
                              }
                            },
                      icon: printer.isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.print_rounded, size: 18),
                      label: const Text('Thermal'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
