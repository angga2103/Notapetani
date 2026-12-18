import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_developer_config.dart';
import '../../../core/utils/snackbar_helper.dart';

class TentangAplikasiScreen extends StatelessWidget {
  const TentangAplikasiScreen({super.key});

  Future<void> _copyText(
    BuildContext context,
    String text,
    String label,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      SnackbarHelper.showSuccess(context, '$label disalin ($text)');
    }
  }

  Future<void> _openDeveloperWhatsApp(BuildContext context) async {
    final uri = Uri.parse(
      'https://wa.me/${AppDeveloperConfig.whatsappE164}'
      '?text=${Uri.encodeComponent('Halo Mas Angga / Mas Ansor, saya pengguna aplikasi Nota Petani.')}',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        SnackbarHelper.showWarning(
          context,
          'WhatsApp tidak ditemukan. Silakan salin nomor ${AppDeveloperConfig.whatsappDisplay}.',
        );
      }
    } catch (_) {
      if (context.mounted) {
        SnackbarHelper.showWarning(
          context,
          'Tidak dapat membuka WhatsApp. Nomor telah tersedia untuk disalin.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Info Developer & Donasi'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 820 : 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => CircleAvatar(
                                radius: 28,
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.14),
                                child: Icon(
                                  Icons.eco_rounded,
                                  size: 28,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppDeveloperConfig.appName,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Versi ${AppDeveloperConfig.appVersion} • 100% Offline & Gratis',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Text(
                        'Dikembangkan oleh',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppDeveloperConfig.developerNames,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        AppDeveloperConfig.developerRole,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Butuh bantuan, lapor bug, atau usul fitur baru?\n'
                        'Hubungi developer via WhatsApp: ${AppDeveloperConfig.whatsappDisplay}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                            ),
                            onPressed: () => _openDeveloperWhatsApp(context),
                            icon: const Icon(Icons.chat_outlined),
                            label: const Text('Hubungi Developer via WhatsApp'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _copyText(
                              context,
                              AppDeveloperConfig.whatsappDisplay,
                              'Nomor WhatsApp',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Salin Nomor WhatsApp'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.favorite_rounded, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Dukung Pengembangan Aplikasi ❤️',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppDeveloperConfig.supportIntro,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (isWide)
                        Row(
                          children: AppDeveloperConfig.donationWallets
                              .map(
                                (w) => Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: _WalletCard(
                                      wallet: w,
                                      onCopy: () => _copyText(
                                        context,
                                        w.number,
                                        'Nomor ${w.name}',
                                      ),
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        )
                      else
                        Column(
                          children: AppDeveloperConfig.donationWallets
                              .map(
                                (w) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _WalletCard(
                                    wallet: w,
                                    onCopy: () => _copyText(
                                      context,
                                      w.number,
                                      'Nomor ${w.name}',
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Terima kasih telah mendukung karya teknologi untuk petani & pelaku hasil bumi Indonesia.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.onCopy,
  });

  final DonationWallet wallet;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
            child: Icon(
              Icons.account_balance_wallet_rounded,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  wallet.name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  wallet.number,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
                Text(
                  wallet.subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: onCopy,
            tooltip: 'Salin nomor ${wallet.name}',
            icon: const Icon(Icons.copy_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
