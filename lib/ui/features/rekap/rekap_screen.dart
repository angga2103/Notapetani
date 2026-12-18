import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/snackbar_helper.dart';
import '../../../data/repositories/nota_repository.dart';
import '../../../domain/models/nota_transaction.dart';
import '../../../domain/services/receipt_formatter.dart';
import '../../../services/export_service.dart';
import '../../core/app_state.dart';
import '../nota/widgets/nota_preview_sheet.dart';

enum _SortMode { dateDesc, dateAsc, totalDesc }

class RekapScreen extends StatefulWidget {
  const RekapScreen({super.key});

  @override
  State<RekapScreen> createState() => _RekapScreenState();
}

class _RekapScreenState extends State<RekapScreen> {
  String? _selectedFarmerId;
  DateTime? _startDate;
  DateTime? _endDate;
  final _searchController = TextEditingController();
  _SortMode _sortMode = _SortMode.dateDesc;

  List<NotaTransaction> _transactions = const [];
  bool _loadingList = false;
  int _lastLoadedRevision = -1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTransactions());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    if (!mounted) return;
    setState(() => _loadingList = true);
    final repo = context.read<AppState>().repository;
    final list = await repo.getTransactions(
      farmerId: _selectedFarmerId,
      startDateLocal:
          _startDate != null ? AppFormatters.localDateKey(_startDate!) : null,
      endDateLocal:
          _endDate != null ? AppFormatters.localDateKey(_endDate!) : null,
      itemSearchQuery: _searchController.text,
    );

    list.sort((a, b) {
      switch (_sortMode) {
        case _SortMode.dateDesc:
          return b.dateTime.compareTo(a.dateTime);
        case _SortMode.dateAsc:
          return a.dateTime.compareTo(b.dateTime);
        case _SortMode.totalDesc:
          return b.totalAmount.compareTo(a.totalAmount);
      }
    });

    if (!mounted) return;
    setState(() {
      _transactions = list;
      _loadingList = false;
    });
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: _startDate != null && _endDate != null
          ? DateTimeRange(start: _startDate!, end: _endDate!)
          : DateTimeRange(
              start: now.subtract(const Duration(days: 7)),
              end: now,
            ),
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked.start;
      _endDate = picked.end;
    });
    await _loadTransactions();
  }

  Future<void> _showDailySummary() async {
    final appState = context.read<AppState>();
    final summary = await appState.repository.getDailySummary(DateTime.now());
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final textSummary = _buildDailySummaryText(summary, appState.settings.storeName);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.summarize_rounded,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ringkasan Harian (${summary.dateKey})',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const Divider(),
                if (summary.transactionCount == 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text('Belum ada transaksi hari ini.'),
                    ),
                  )
                else ...[
                  Text(
                    '${summary.transactionCount} transaksi • Total ${AppFormatters.rupiah(summary.totalOmzet)}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: summary.groupedCommodities.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final item = summary.groupedCommodities[i];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${AppFormatters.formatQty(item.qty)} ${item.unit} × ${AppFormatters.rupiah(item.price)}',
                          ),
                          trailing: Text(
                            AppFormatters.rupiah(item.subtotal),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: textSummary));
                        if (ctx.mounted) {
                          SnackbarHelper.showSuccess(
                            ctx,
                            'Ringkasan harian disalin!',
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Salin Ringkasan Admin'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _buildDailySummaryText(DailyAdminSummary summary, String storeName) {
    final buf = StringBuffer();
    buf.writeln('RINGKASAN HARIAN - $storeName');
    buf.writeln('Tanggal: ${summary.dateKey}');
    buf.writeln('Jumlah Nota: ${summary.transactionCount}');
    buf.writeln('==============================');
    for (final item in summary.groupedCommodities) {
      buf.writeln(
        '${item.name}: ${AppFormatters.formatQty(item.qty)} ${item.unit} = ${AppFormatters.rupiah(item.subtotal)}',
      );
    }
    buf.writeln('==============================');
    buf.write('TOTAL OMZET: ${AppFormatters.rupiah(summary.totalOmzet)}');
    return buf.toString();
  }

  Future<void> _exportCsv() async {
    if (_transactions.isEmpty) {
      SnackbarHelper.showWarning(context, 'Tidak ada data untuk diekspor.');
      return;
    }
    final settings = context.read<AppState>().settings;
    final csv = ExportService.buildCsv(
      store: settings,
      transactions: _transactions,
    );
    final dateStr = AppFormatters.localDateKey(DateTime.now());
    await ExportService.shareTextFile(
      fileName: 'rekap_nota_petani_$dateStr.csv',
      content: csv,
      subject: 'Rekap Nota Petani ($dateStr)',
    );
  }

  Future<void> _confirmDelete(NotaTransaction trx) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Nota?'),
        content: Text(
          'Hapus transaksi ${trx.farmerName} tanggal ${AppFormatters.formatDateTimeNota(trx.dateTime)}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<AppState>().deleteTransaction(trx.id);
    await _loadTransactions();
    if (mounted) {
      SnackbarHelper.showSuccess(context, 'Transaksi berhasil dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    if (_lastLoadedRevision != appState.dataRevision && !_loadingList) {
      _lastLoadedRevision = appState.dataRevision;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadTransactions();
      });
    }
    final theme = Theme.of(context);
    final stats = appState.stats;
    final filteredGrandTotal =
        _transactions.fold<double>(0, (s, t) => s + t.totalAmount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rekap & Analisis'),
        actions: [
          IconButton(
            tooltip: 'Ringkasan Harian Admin',
            onPressed: _showDailySummary,
            icon: const Icon(Icons.summarize_outlined),
          ),
          IconButton(
            tooltip: 'Ekspor CSV (Excel)',
            onPressed: _exportCsv,
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await appState.refreshAll();
          await _loadTransactions();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Dashboard Stats Row
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: 'Total Omzet',
                    value: AppFormatters.rupiahCompact(stats.totalOmzet),
                    subValue: AppFormatters.rupiah(stats.totalOmzet),
                    color: theme.colorScheme.primary,
                    icon: Icons.payments_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatTile(
                    label: 'Trx Hari Ini',
                    value: '${stats.trxTodayCount}',
                    subValue: 'Nota lokal hari ini',
                    color: const Color(0xFF0284C7),
                    icon: Icons.today_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _StatTile(
              label: 'Petani Terbaik Bulan Ini',
              value: stats.bestFarmerThisMonth,
              subValue: 'Berdasarkan akumulasi omzet bulan berjalan',
              color: const Color(0xFFD97706),
              icon: Icons.emoji_events_rounded,
            ),
            const SizedBox(height: 14),

            // 7-Day Chart Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Omzet 7 Hari Terakhir',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 170,
                      child: _build7DayChart(stats.last7DaysTotals, theme),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Filter Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Filter Transaksi',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: _selectedFarmerId,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Petani',
                        prefixIcon: Icon(Icons.person_search_rounded),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Semua Petani'),
                        ),
                        ...appState.farmers.map(
                          (f) => DropdownMenuItem<String?>(
                            value: f.id,
                            child: Text(f.name),
                          ),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedFarmerId = val);
                        _loadTransactions();
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) => _loadTransactions(),
                      decoration: const InputDecoration(
                        labelText: 'Cari nama barang / petani',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDateRange,
                            icon: const Icon(Icons.date_range_rounded, size: 18),
                            label: Text(
                              _startDate != null && _endDate != null
                                  ? '${AppFormatters.formatDateShort(_startDate!)} - ${AppFormatters.formatDateShort(_endDate!)}'
                                  : 'Filter Tanggal',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        PopupMenuButton<_SortMode>(
                          initialValue: _sortMode,
                          onSelected: (m) {
                            setState(() => _sortMode = m);
                            _loadTransactions();
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: _SortMode.dateDesc,
                              child: Text('Tanggal Terbaru'),
                            ),
                            PopupMenuItem(
                              value: _SortMode.dateAsc,
                              child: Text('Tanggal Terlama'),
                            ),
                            PopupMenuItem(
                              value: _SortMode.totalDesc,
                              child: Text('Total Tertinggi'),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.colorScheme.outline
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.sort_rounded, size: 18),
                                SizedBox(width: 4),
                                Text('Urutkan'),
                              ],
                            ),
                          ),
                        ),
                        if (_startDate != null ||
                            _selectedFarmerId != null ||
                            _searchController.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Reset Filter',
                            onPressed: () {
                              setState(() {
                                _selectedFarmerId = null;
                                _startDate = null;
                                _endDate = null;
                                _searchController.clear();
                              });
                              _loadTransactions();
                            },
                            icon: const Icon(Icons.clear_rounded),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Grand Total Summary Banner for Filtered Results
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_transactions.length} Nota Ditemukan',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  Text(
                    AppFormatters.rupiah(filteredGrandTotal),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            if (_loadingList)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_transactions.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text('Belum ada transaksi yang cocok dengan filter.'),
                ),
              )
            else
              ..._transactions.map(
                (trx) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildTransactionCard(trx, theme, appState),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
    NotaTransaction trx,
    ThemeData theme,
    AppState appState,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trx.farmerName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        AppFormatters.formatDateTimeNota(trx.dateTime),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  AppFormatters.rupiah(trx.totalAmount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: trx.items
                  .map(
                    (i) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i.name} (${AppFormatters.formatQty(i.qty)} ${i.unit})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    NotaPreviewSheet.show(
                      context,
                      notaText: ReceiptFormatter.formatFromTransaction(
                        trx,
                        width: ReceiptFormatter.widthForFontSize(
                          appState.settings.printerFontSize,
                        ),
                      ),
                      farmerWhatsapp: trx.farmerWhatsapp,
                      settings: appState.settings,
                    );
                  },
                  icon: const Icon(Icons.receipt_long_rounded, size: 18),
                  label: const Text('Nota'),
                ),
                TextButton.icon(
                  onPressed: () => appState.startEditing(trx),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                  ),
                  onPressed: () => _confirmDelete(trx),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Hapus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _build7DayChart(Map<String, double> totals, ThemeData theme) {
    final entries = totals.entries.toList();
    if (entries.isEmpty) {
      return const Center(child: Text('Belum ada data grafik'));
    }
    final maxY = entries.fold<double>(
      0,
      (m, e) => e.value > m ? e.value : m,
    );

    return BarChart(
      BarChartData(
        maxY: maxY <= 0 ? 100000 : maxY * 1.2,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (v) => FlLine(
            color: theme.dividerColor.withValues(alpha: 0.2),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (val, _) => Text(
                AppFormatters.rupiahCompact(val),
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= entries.length) return const SizedBox();
                final key = entries[idx].key; // yyyy-MM-dd
                final label = '${key.substring(8, 10)}/${key.substring(5, 7)}';
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(entries.length, (i) {
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: entries[i].value,
                width: 18,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
                color: theme.colorScheme.primary,
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.subValue,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final String subValue;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    value,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subValue,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
