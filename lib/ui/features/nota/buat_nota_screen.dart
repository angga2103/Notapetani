import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/snackbar_helper.dart';
import '../../../domain/models/nota_item.dart';
import '../../../domain/models/nota_transaction.dart';
import '../../../domain/services/receipt_formatter.dart';
import '../../../services/bluetooth_printer_service.dart';
import '../../../services/whatsapp_service.dart';
import '../../core/app_state.dart';
import 'widgets/nota_preview_sheet.dart';

class _CommodityDraft {
  _CommodityDraft({
    String? name,
    String? unit,
    String? priceText,
    List<double>? weights,
  })  : nameController = TextEditingController(text: name ?? ''),
        unitController = TextEditingController(text: unit ?? 'Kg'),
        priceController = TextEditingController(text: priceText ?? ''),
        qtyController = TextEditingController(),
        qtyFocusNode = FocusNode(),
        weights = List<double>.from(weights ?? const []);

  final TextEditingController nameController;
  final TextEditingController unitController;
  final TextEditingController priceController;
  final TextEditingController qtyController;
  final FocusNode qtyFocusNode;
  final List<double> weights;

  double get price => AppFormatters.parsePrice(priceController.text);

  List<double> get effectiveWeights {
    final pending = AppFormatters.parseQty(qtyController.text);
    if (pending > 0) {
      return [...weights, pending];
    }
    return weights;
  }

  double get totalQty => effectiveWeights.fold<double>(0, (s, w) => s + w);

  double get totalAmount => totalQty * price;

  void dispose() {
    nameController.dispose();
    unitController.dispose();
    priceController.dispose();
    qtyController.dispose();
    qtyFocusNode.dispose();
  }
}

class BuatNotaScreen extends StatefulWidget {
  const BuatNotaScreen({super.key});

  @override
  State<BuatNotaScreen> createState() => _BuatNotaScreenState();
}

class _BuatNotaScreenState extends State<BuatNotaScreen> {
  static const _uuid = Uuid();
  static const List<String> _quickUnits = [
    'Kg',
    'Bj',
    'Ikat',
    'Karung',
    'Ons',
    'Liter',
  ];

  final _farmerNameController = TextEditingController();
  final _farmerWaController = TextEditingController();
  final _scrollController = ScrollController();

  DateTime _selectedDateTime = DateTime.now();
  String? _editingTxId;
  final List<_CommodityDraft> _drafts = [];

  @override
  void initState() {
    super.initState();
    _drafts.add(_CommodityDraft());
  }

  @override
  void dispose() {
    _farmerNameController.dispose();
    _farmerWaController.dispose();
    _scrollController.dispose();
    for (final d in _drafts) {
      d.dispose();
    }
    super.dispose();
  }

  void _syncEditingIfNeeded(AppState appState) {
    final editTx = appState.editingTransaction;
    if (editTx != null && editTx.id != _editingTxId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadTransactionIntoForm(editTx);
      });
    }
  }

  void _loadTransactionIntoForm(NotaTransaction trx) {
    setState(() {
      _editingTxId = trx.id;
      _farmerNameController.text = trx.farmerName;
      _farmerWaController.text = trx.farmerWhatsapp;
      _selectedDateTime = trx.dateTime;

      for (final d in _drafts) {
        d.dispose();
      }
      _drafts.clear();

      // Group items with same (name, unit, price) into a single commodity card with multiple weights!
      final grouped = <String, _CommodityDraft>{};
      for (final item in trx.items) {
        final key =
            '${item.name.trim().toLowerCase()}|${item.unit.trim().toLowerCase()}|${item.price.round()}';
        final existing = grouped[key];
        if (existing != null) {
          existing.weights.add(item.qty);
        } else {
          grouped[key] = _CommodityDraft(
            name: item.name,
            unit: item.unit,
            priceText: item.price > 0 ? item.price.round().toString() : '',
            weights: [item.qty],
          );
        }
      }
      if (grouped.isEmpty) {
        _drafts.add(_CommodityDraft());
      } else {
        _drafts.addAll(grouped.values);
      }
    });
  }

  void _resetForm(AppState appState) {
    appState.clearEditing();
    setState(() {
      _editingTxId = null;
      _farmerNameController.clear();
      _farmerWaController.clear();
      _selectedDateTime = DateTime.now();
      for (final d in _drafts) {
        d.dispose();
      }
      _drafts
        ..clear()
        ..add(_CommodityDraft());
    });
  }

  void _addCommodityCard() {
    setState(() {
      _drafts.add(_CommodityDraft());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _removeCommodityCard(int index) {
    if (_drafts.length <= 1) {
      setState(() {
        _drafts[0].nameController.clear();
        _drafts[0].unitController.text = 'Kg';
        _drafts[0].priceController.clear();
        _drafts[0].qtyController.clear();
        _drafts[0].weights.clear();
      });
      return;
    }
    setState(() {
      final removed = _drafts.removeAt(index);
      removed.dispose();
    });
  }

  void _commitWeight(_CommodityDraft draft, {String? overrideRaw}) {
    final raw = overrideRaw ?? draft.qtyController.text;
    final val = AppFormatters.parseQty(raw);
    if (val <= 0) {
      SnackbarHelper.showWarning(context, 'Masukkan angka timbangan > 0.');
      return;
    }
    setState(() {
      draft.weights.add(val);
      draft.qtyController.clear();
    });
    draft.qtyFocusNode.requestFocus();
  }

  List<NotaItem> _buildNotaItems() {
    final items = <NotaItem>[];
    var order = 0;
    for (final d in _drafts) {
      final name = d.nameController.text.trim();
      if (name.isEmpty) continue;
      final unit = d.unitController.text.trim().isEmpty
          ? 'Kg'
          : d.unitController.text.trim();
      final price = d.price;
      for (final w in d.effectiveWeights) {
        if (w <= 0) continue;
        items.add(
          NotaItem(
            id: _uuid.v4(),
            name: name,
            qty: w,
            unit: unit,
            price: price,
            sortOrder: order++,
          ),
        );
      }
    }
    return items;
  }

  double get _grandTotal =>
      _drafts.fold<double>(0, (sum, d) => sum + (d.nameController.text.trim().isEmpty ? 0 : d.totalAmount));

  int get _totalTimbangan => _drafts.fold<int>(
        0,
        (sum, d) => sum + (d.nameController.text.trim().isEmpty ? 0 : d.effectiveWeights.length),
      );

  String _buildCurrentReceiptText(AppState appState) {
    final items = _buildNotaItems();
    return ReceiptFormatter.formatThermalText(
      storeName: appState.settings.storeName,
      storeAddress: appState.settings.storeAddress,
      storeWhatsapp: appState.settings.storeWhatsapp,
      farmerName: _farmerNameController.text.trim(),
      dateTime: _selectedDateTime,
      items: items,
    );
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (!mounted) return;
    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _selectedDateTime.hour,
        time?.minute ?? _selectedDateTime.minute,
      );
    });
  }

  Future<void> _saveNota(AppState appState) async {
    final farmerName = _farmerNameController.text.trim();
    if (farmerName.isEmpty) {
      SnackbarHelper.showError(context, 'Isi nama petani terlebih dahulu!');
      return;
    }
    final items = _buildNotaItems();
    if (items.isEmpty) {
      SnackbarHelper.showError(
        context,
        'Minimal 1 barang dengan jumlah timbangan valid!',
      );
      return;
    }

    final isEdit = _editingTxId != null;
    final saved = await appState.saveTransaction(
      existingId: _editingTxId,
      farmerName: farmerName,
      farmerWhatsapp: _farmerWaController.text.trim(),
      dateTime: _selectedDateTime,
      items: items,
    );

    if (!mounted) return;
    final notaText = ReceiptFormatter.formatFromTransaction(saved);
    _resetForm(appState);

    await _showSaveSuccessDialog(
      saved: saved,
      notaText: notaText,
      isEdit: isEdit,
      appState: appState,
    );
  }

  Future<void> _showSaveSuccessDialog({
    required NotaTransaction saved,
    required String notaText,
    required bool isEdit,
    required AppState appState,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final printer = ctx.watch<BluetoothPrinterService>();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF16A34A),
                    size: 30,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isEdit ? 'Nota Berhasil Diperbarui!' : 'Nota Berhasil Disimpan!',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${saved.farmerName} • ${AppFormatters.rupiah(saved.totalAmount)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: notaText));
                          if (ctx.mounted) {
                            SnackbarHelper.showSuccess(ctx, 'Nota disalin!');
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Salin'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: printer.isBusy
                            ? null
                            : () async {
                                try {
                                  await printer.printRawReceiptText(
                                    notaText,
                                    fallbackMac: appState.settings.printerMac,
                                    fallbackName: appState.settings.printerName,
                                  );
                                  if (ctx.mounted) {
                                    SnackbarHelper.showSuccess(
                                      ctx,
                                      'Cetak thermal berhasil!',
                                    );
                                  }
                                } catch (e) {
                                  if (ctx.mounted) {
                                    SnackbarHelper.showError(
                                      ctx,
                                      e.toString().replaceFirst('Bad state: ', ''),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.print_rounded, size: 18),
                        label: const Text('Thermal'),
                      ),
                    ),
                  ],
                ),
                if (saved.farmerWhatsapp.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                      ),
                      onPressed: () async {
                        await WhatsAppService.sendNota(
                          phone: saved.farmerWhatsapp,
                          notaText: notaText,
                        );
                      },
                      icon: const Icon(Icons.chat_rounded),
                      label: Text('Kirim Nota ke ${saved.farmerName} via WhatsApp'),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Buat Nota Baru'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPreview(AppState appState) {
    final items = _buildNotaItems();
    if (_farmerNameController.text.trim().isEmpty && items.isEmpty) {
      SnackbarHelper.showWarning(context, 'Isi nama petani atau barang dahulu.');
      return;
    }
    NotaPreviewSheet.show(
      context,
      notaText: _buildCurrentReceiptText(appState),
      farmerWhatsapp: _farmerWaController.text.trim(),
      settings: appState.settings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    _syncEditingIfNeeded(appState);

    final theme = Theme.of(context);
    final printer = context.watch<BluetoothPrinterService>();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Buat Nota'),
                  Text(
                    appState.settings.storeName,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Pratinjau Nota',
            onPressed: () => _openPreview(appState),
            icon: const Icon(Icons.visibility_outlined),
          ),
          IconButton(
            tooltip: 'Reset Form',
            onPressed: () => _resetForm(appState),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_editingTxId != null)
            Container(
              width: double.infinity,
              color: Colors.amber.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.edit_note_rounded, color: Colors.amber.shade900),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode Edit Nota aktif',
                      style: TextStyle(
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _resetForm(appState),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // 1. Farmer & DateTime Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Data Petani & Waktu',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Autocomplete<String>(
                          optionsBuilder: (textEditingValue) {
                            final q = textEditingValue.text.trim().toLowerCase();
                            if (q.isEmpty) {
                              return appState.farmers
                                  .take(6)
                                  .map((f) => f.name);
                            }
                            return appState.farmers
                                .where((f) => f.name.toLowerCase().contains(q))
                                .take(8)
                                .map((f) => f.name);
                          },
                          onSelected: (selection) {
                            _farmerNameController.text = selection;
                            final match = appState.farmers.where(
                              (f) => f.name.toLowerCase() == selection.toLowerCase(),
                            );
                            if (match.isNotEmpty &&
                                match.first.whatsapp.isNotEmpty) {
                              _farmerWaController.text = match.first.whatsapp;
                            }
                            setState(() {});
                          },
                          fieldViewBuilder:
                              (ctx, textController, focusNode, onSubmitted) {
                            if (textController.text !=
                                _farmerNameController.text) {
                              textController.value = _farmerNameController.value;
                            }
                            return TextField(
                              controller: textController,
                              focusNode: focusNode,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (v) {
                                _farmerNameController.text = v;
                              },
                              decoration: const InputDecoration(
                                labelText: 'Nama Petani',
                                hintText: 'Ketik atau pilih nama petani...',
                                prefixIcon: Icon(Icons.person_rounded),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _farmerWaController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'No. WhatsApp (Opsional)',
                                  hintText: '0812...',
                                  prefixIcon: Icon(Icons.chat_outlined),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: _pickDateTime,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: theme.colorScheme.outline
                                          .withValues(alpha: 0.18),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 16,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        AppFormatters.formatDateTimeNota(
                                          _selectedDateTime,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  _selectedDateTime = DateTime.now();
                                });
                              },
                              child: const Text('Sekarang'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // 2. Commodity Cards
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Komoditas & Timbangan',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Tips: ketik ".." di Qty untuk tambah cepat',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                ...List.generate(_drafts.length, (index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _buildCommodityCard(index, _drafts[index], appState),
                  );
                }),

                OutlinedButton.icon(
                  onPressed: _addCommodityCard,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  label: const Text('Tambah Komoditas Lain'),
                ),
              ],
            ),
          ),

          // 3. Sticky Bottom Checkout Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total ($_totalTimbangan timbangan)',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        AppFormatters.rupiah(_grandTotal),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Pratinjau Nota',
                        onPressed: () => _openPreview(appState),
                        icon: const Icon(Icons.receipt_outlined),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'Salin Teks Nota',
                        onPressed: () async {
                          final text = _buildCurrentReceiptText(appState);
                          await Clipboard.setData(ClipboardData(text: text));
                          if (context.mounted) {
                            SnackbarHelper.showSuccess(
                              context,
                              'Nota disalin ke clipboard!',
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'Cetak Thermal',
                        onPressed: printer.isBusy
                            ? null
                            : () async {
                                final items = _buildNotaItems();
                                if (_farmerNameController.text.trim().isEmpty ||
                                    items.isEmpty) {
                                  SnackbarHelper.showWarning(
                                    context,
                                    'Lengkapi nama petani & barang dahulu.',
                                  );
                                  return;
                                }
                                try {
                                  await printer.printRawReceiptText(
                                    _buildCurrentReceiptText(appState),
                                    fallbackMac: appState.settings.printerMac,
                                    fallbackName: appState.settings.printerName,
                                  );
                                  if (context.mounted) {
                                    SnackbarHelper.showSuccess(
                                      context,
                                      'Cetak thermal berhasil!',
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
                        icon: const Icon(Icons.print_rounded),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _saveNota(appState),
                          icon: const Icon(Icons.save_rounded),
                          label: Text(
                            _editingTxId != null ? 'Update Nota' : 'Simpan Nota',
                          ),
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

  Widget _buildCommodityCard(
    int index,
    _CommodityDraft draft,
    AppState appState,
  ) {
    final theme = Theme.of(context);
    final weights = draft.weights;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Barang #${index + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Hapus Komoditas',
                  onPressed: () => _removeCommodityCard(index),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.red.shade600,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Nama Barang with Autocomplete
            Autocomplete<String>(
              optionsBuilder: (val) {
                final q = val.text.trim().toLowerCase();
                if (q.isEmpty) {
                  return appState.catalog.take(6).map((c) => c.name);
                }
                return appState.catalog
                    .where((c) => c.name.toLowerCase().contains(q))
                    .take(8)
                    .map((c) => c.name);
              },
              onSelected: (selected) {
                draft.nameController.text = selected;
                final match = appState.catalog.where(
                  (c) => c.name.toLowerCase() == selected.toLowerCase(),
                );
                if (match.isNotEmpty) {
                  draft.unitController.text = match.first.lastUnit;
                  if (match.first.lastPrice > 0 &&
                      draft.priceController.text.trim().isEmpty) {
                    draft.priceController.text =
                        match.first.lastPrice.round().toString();
                  }
                }
                setState(() {});
                draft.qtyFocusNode.requestFocus();
              },
              fieldViewBuilder: (ctx, textCtrl, focusNode, onSubmitted) {
                if (textCtrl.text != draft.nameController.text) {
                  textCtrl.value = draft.nameController.value;
                }
                return TextField(
                  controller: textCtrl,
                  focusNode: focusNode,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (v) {
                    draft.nameController.text = v;
                    setState(() {});
                  },
                  decoration: const InputDecoration(
                    labelText: 'Nama Barang',
                    hintText: 'Contoh: Cabe, Jagung, Blonceng...',
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                );
              },
            ),

            const SizedBox(height: 10),

            // Satuan (ketik bebas) + Harga Satuan
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: draft.unitController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Satuan',
                      hintText: 'Kg / Bj / dll',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: draft.priceController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Harga / Satuan',
                      hintText: '0',
                      prefixText: 'Rp ',
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Quick-pick unit chips (still freely editable above!)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickUnits.map((u) {
                  final selected =
                      draft.unitController.text.trim().toLowerCase() ==
                          u.toLowerCase();
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(u, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() {
                          draft.unitController.text = u;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            const Divider(height: 20),

            // Practical Repeated Weighing Section
            Text(
              'Timbangan / Qty',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft.qtyController,
                    focusNode: draft.qtyFocusNode,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    onChanged: (v) {
                      if (v.contains('..')) {
                        final cleaned = v.replaceAll('..', '').trim();
                        _commitWeight(draft, overrideRaw: cleaned);
                      } else {
                        setState(() {});
                      }
                    },
                    onSubmitted: (_) => _commitWeight(draft),
                    decoration: InputDecoration(
                      hintText: 'Ketik berat/qty (cth: 12.5)',
                      suffixText: draft.unitController.text.trim().isEmpty
                          ? 'Kg'
                          : draft.unitController.text.trim(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _commitWeight(draft),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Timbang'),
                ),
              ],
            ),

            if (weights.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List.generate(weights.length, (wIdx) {
                  final unit = draft.unitController.text.trim().isEmpty
                      ? 'Kg'
                      : draft.unitController.text.trim();
                  return InputChip(
                    label: Text(
                      '${AppFormatters.formatQty(weights[wIdx])} $unit',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    onDeleted: () {
                      setState(() {
                        weights.removeAt(wIdx);
                      });
                    },
                    visualDensity: VisualDensity.compact,
                  );
                }),
              ),
            ],

            if (draft.totalQty > 0) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${draft.effectiveWeights.length}x timbang • Total ${AppFormatters.formatQty(draft.totalQty)} ${draft.unitController.text.trim().isEmpty ? 'Kg' : draft.unitController.text.trim()}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      AppFormatters.rupiah(draft.totalAmount),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
