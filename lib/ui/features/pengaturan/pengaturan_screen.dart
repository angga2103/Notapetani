import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/snackbar_helper.dart';
import '../../../services/bluetooth_printer_service.dart';
import '../../../services/export_service.dart';
import '../../core/app_state.dart';

class PengaturanScreen extends StatefulWidget {
  const PengaturanScreen({super.key});

  @override
  State<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends State<PengaturanScreen> {
  final _storeNameCtrl = TextEditingController();
  final _storeAddrCtrl = TextEditingController();
  final _storeWaCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _storeAddrCtrl.dispose();
    _storeWaCtrl.dispose();
    super.dispose();
  }

  void _syncControllers(AppState appState) {
    if (_loaded) return;
    _storeNameCtrl.text = appState.settings.storeName;
    _storeAddrCtrl.text = appState.settings.storeAddress;
    _storeWaCtrl.text = appState.settings.storeWhatsapp;
    _loaded = true;
  }

  Future<void> _saveStoreInfo(AppState appState) async {
    await appState.updateSettings(
      appState.settings.copyWith(
        storeName: _storeNameCtrl.text.trim().isEmpty
            ? 'Lapak Hasil Bumi'
            : _storeNameCtrl.text.trim(),
        storeAddress: _storeAddrCtrl.text.trim(),
        storeWhatsapp: _storeWaCtrl.text.trim(),
      ),
    );
    if (mounted) {
      SnackbarHelper.showSuccess(context, 'Informasi toko berhasil disimpan!');
    }
  }

  Future<void> _selectPrinter(
    AppState appState,
    BluetoothPrinterService printer,
  ) async {
    try {
      final devices = await printer.loadPairedDevices();
      if (!mounted) return;
      if (devices.isEmpty) {
        SnackbarHelper.showWarning(
          context,
          'Tidak ada printer Bluetooth yang ter-pairing di pengaturan HP.',
        );
        return;
      }

      final chosen = await showModalBottomSheet<BluetoothInfo>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Pilih Printer Thermal 58mm',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              const Divider(height: 1),
              ...devices.map(
                (d) => ListTile(
                  leading: const Icon(Icons.print_rounded),
                  title: Text(d.name),
                  subtitle: Text(d.macAdress),
                  onTap: () => Navigator.pop(ctx, d),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      );

      if (chosen == null || !mounted) return;
      final ok = await printer.connect(
        mac: chosen.macAdress,
        name: chosen.name,
      );
      if (ok) {
        await appState.updateSettings(
          appState.settings.copyWith(
            printerMac: chosen.macAdress,
            printerName: chosen.name,
          ),
        );
        if (mounted) {
          SnackbarHelper.showSuccess(
            context,
            'Terhubung ke ${chosen.name}!',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(
          context,
          e.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  Future<void> _backupJson(AppState appState) async {
    final jsonStr = await appState.repository.exportBackupJson();
    await appState.refreshAll();
    final dateStr = AppFormatters.localDateKey(DateTime.now());
    await ExportService.shareTextFile(
      fileName: 'backup-nota-petani-$dateStr.json',
      content: jsonStr,
      subject: 'Backup Nota Petani ($dateStr)',
    );
  }

  Future<void> _restoreJson(AppState appState) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked.isEmpty || picked.first.path == null || !mounted) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Data Backup?'),
        content: const Text(
          'Ini akan menimpa semua data transaksi saat ini dengan data dari file backup (mendukung backup versi Web lama maupun APK). Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final raw = await File(picked.first.path!).readAsString();
      final count = await appState.repository.importBackupJson(raw);
      _loaded = false;
      await appState.refreshAll();
      if (mounted) {
        SnackbarHelper.showSuccess(
          context,
          'Berhasil me-restore $count transaksi!',
        );
      }
    } catch (e) {
      if (mounted) {
        SnackbarHelper.showError(
          context,
          'File backup tidak valid: $e',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final printer = context.watch<BluetoothPrinterService>();
    _syncControllers(appState);

    final theme = Theme.of(context);
    final pendingBackup = appState.settings.transactionsSinceBackup;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Toko, Printer & Backup'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // 1. Info Toko
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storefront_rounded, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Informasi Toko / Lapak',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _storeNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Toko / Lapak',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _storeAddrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Alamat',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _storeWaCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. WhatsApp Toko',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _saveStoreInfo(appState),
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Simpan Info Toko'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 2. Printer Bluetooth Thermal
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.bluetooth_rounded, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Printer Thermal 58mm',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: printer.isConnected
                          ? Colors.green.withValues(alpha: 0.1)
                          : theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          printer.isConnected
                              ? Icons.print_rounded
                              : Icons.print_disabled_rounded,
                          color: printer.isConnected
                              ? const Color(0xFF16A34A)
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                printer.isConnected
                                    ? 'Terhubung: ${printer.connectedName ?? appState.settings.printerName ?? 'Printer'}'
                                    : (appState.settings.printerName != null
                                        ? 'Tersimpan: ${appState.settings.printerName} (Belum aktif)'
                                        : 'Belum ada printer dipilih'),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              if (appState.settings.printerMac != null)
                                Text(
                                  appState.settings.printerMac!,
                                  style: theme.textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Ukuran Font Cetak Thermal',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Standar Tebal'),
                        selected: appState.settings.printerFontSize == 'normal_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'normal_bold',
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Tinggi & Jelas (Rekomendasi)'),
                        selected: appState.settings.printerFontSize == 'tall_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'tall_bold',
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Ekstra Besar (2x2)'),
                        selected: appState.settings.printerFontSize == 'large_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'large_bold',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: printer.isBusy
                              ? null
                              : () => _selectPrinter(appState, printer),
                          icon: const Icon(Icons.bluetooth_searching_rounded),
                          label: const Text('Pilih Printer'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: printer.isBusy
                              ? null
                              : () async {
                                  try {
                                    await printer.printRawReceiptText(
                                      'TEST CETAK NOTA PETANI\n'
                                      '================================\n'
                                      'Printer Thermal 58mm OK!\n'
                                      '${appState.settings.storeName}',
                                      fallbackMac: appState.settings.printerMac,
                                      fallbackName: appState.settings.printerName,
                                      printerFontSize:
                                          appState.settings.printerFontSize,
                                    );
                                    if (context.mounted) {
                                      SnackbarHelper.showSuccess(
                                        context,
                                        'Test cetak berhasil!',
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
                          icon: const Icon(Icons.receipt_outlined),
                          label: const Text('Test Cetak'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 3. Backup & Restore
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.backup_rounded, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Backup & Restore Data',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: pendingBackup == 0
                          ? Colors.green.withValues(alpha: 0.12)
                          : pendingBackup < 5
                              ? Colors.blue.withValues(alpha: 0.12)
                              : Colors.amber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      pendingBackup == 0
                          ? 'Data Anda aman dan sudah ter-backup.'
                          : '$pendingBackup transaksi baru belum di-backup.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: pendingBackup == 0
                            ? const Color(0xFF15803D)
                            : pendingBackup < 5
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Ukuran Font Cetak Thermal',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Standar Tebal'),
                        selected: appState.settings.printerFontSize == 'normal_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'normal_bold',
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Tinggi & Jelas (Rekomendasi)'),
                        selected: appState.settings.printerFontSize == 'tall_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'tall_bold',
                          ),
                        ),
                      ),
                      ChoiceChip(
                        label: const Text('Ekstra Besar (2x2)'),
                        selected: appState.settings.printerFontSize == 'large_bold',
                        onSelected: (_) => appState.updateSettings(
                          appState.settings.copyWith(
                            printerFontSize: 'large_bold',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _backupJson(appState),
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Backup JSON'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _restoreJson(appState),
                          icon: const Icon(Icons.upload_file_rounded),
                          label: const Text('Restore JSON'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
