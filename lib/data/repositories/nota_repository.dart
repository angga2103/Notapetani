import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/formatters.dart';
import '../../domain/models/farmer.dart';
import '../../domain/models/nota_item.dart';
import '../../domain/models/nota_transaction.dart';
import '../../domain/models/store_settings.dart';
import '../database/app_database.dart';

class CatalogItemSuggestion {
  const CatalogItemSuggestion({
    required this.name,
    required this.lastUnit,
    required this.lastPrice,
  });

  final String name;
  final String lastUnit;
  final double lastPrice;
}

class DashboardStats {
  const DashboardStats({
    required this.totalOmzet,
    required this.trxTodayCount,
    required this.bestFarmerThisMonth,
    required this.last7DaysTotals,
  });

  final double totalOmzet;
  final int trxTodayCount;
  final String bestFarmerThisMonth;
  final Map<String, double> last7DaysTotals;
}

class DailyAdminSummary {
  const DailyAdminSummary({
    required this.dateKey,
    required this.transactionCount,
    required this.totalOmzet,
    required this.groupedCommodities,
  });

  final String dateKey;
  final int transactionCount;
  final double totalOmzet;
  final List<NotaItem> groupedCommodities;
}

class NotaRepository {
  NotaRepository({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<StoreSettings> loadSettings() async {
    final db = await _db.database;
    final rows = await db.query('settings');
    final map = <String, dynamic>{};
    for (final row in rows) {
      final key = row['key'] as String;
      final val = row['value'] as String?;
      if (key == 'transactionsSinceBackup') {
        map[key] = int.tryParse(val ?? '0') ?? 0;
      } else {
        map[key] = val;
      }
    }
    return StoreSettings.fromMap(map);
  }

  Future<void> saveSettings(StoreSettings settings) async {
    final db = await _db.database;
    final batch = db.batch();
    final map = settings.toMap();
    for (final entry in map.entries) {
      if (entry.value == null) {
        batch.delete('settings', where: 'key = ?', whereArgs: [entry.key]);
      } else {
        batch.insert(
          'settings',
          {'key': entry.key, 'value': entry.value.toString()},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
    await batch.commit(noResult: true);
  }

  Future<List<Farmer>> getFarmers() async {
    final db = await _db.database;
    final rows = await db.query('farmers', orderBy: 'name COLLATE NOCASE ASC');
    return rows.map(Farmer.fromDbMap).toList();
  }

  Future<List<CatalogItemSuggestion>> getCatalogSuggestions() async {
    final db = await _db.database;
    final rows = await db.query(
      'item_catalog',
      orderBy: 'usage_count DESC, display_name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (r) => CatalogItemSuggestion(
            name: r['display_name'] as String,
            lastUnit: (r['last_unit'] as String?) ?? 'Kg',
            lastPrice: (r['last_price'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
  }

  Future<Farmer> _upsertFarmer(
    Transaction txn, {
    required String name,
    required String whatsapp,
  }) async {
    final trimmed = name.trim();
    final lower = trimmed.toLowerCase();
    final now = DateTime.now().toIso8601String();
    final existing = await txn.query(
      'farmers',
      where: 'name_lower = ?',
      whereArgs: [lower],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final farmer = Farmer.fromDbMap(existing.first);
      final nextWa = whatsapp.trim().isNotEmpty ? whatsapp.trim() : farmer.whatsapp;
      await txn.update(
        'farmers',
        {
          'name': trimmed,
          'whatsapp': nextWa,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [farmer.id],
      );
      return Farmer(
        id: farmer.id,
        name: trimmed,
        whatsapp: nextWa,
        createdAt: farmer.createdAt,
        updatedAt: DateTime.parse(now),
      );
    }

    final farmer = Farmer(
      id: _uuid.v4(),
      name: trimmed,
      whatsapp: whatsapp.trim(),
      createdAt: DateTime.parse(now),
      updatedAt: DateTime.parse(now),
    );
    await txn.insert('farmers', farmer.toDbMap());
    return farmer;
  }

  Future<NotaTransaction> saveTransaction({
    String? existingId,
    required String farmerName,
    required String farmerWhatsapp,
    required StoreSettings store,
    required DateTime dateTime,
    required List<NotaItem> items,
  }) async {
    final db = await _db.database;
    final cleanItems = items
        .where((i) => i.name.trim().isNotEmpty && i.qty > 0)
        .toList();

    final txId = (existingId != null && existingId.isNotEmpty)
        ? existingId
        : _uuid.v4();
    final nowStr = DateTime.now().toIso8601String();
    final localDate = AppFormatters.localDateKey(dateTime);
    final totalAmount = cleanItems.fold<double>(0, (s, i) => s + i.subtotal);

    late Farmer savedFarmer;
    await db.transaction((txn) async {
      savedFarmer = await _upsertFarmer(
        txn,
        name: farmerName,
        whatsapp: farmerWhatsapp,
      );

      final existingTx = await txn.query(
        'transactions',
        columns: ['created_at'],
        where: 'id = ?',
        whereArgs: [txId],
        limit: 1,
      );
      final createdAt = existingTx.isNotEmpty
          ? existingTx.first['created_at'] as String
          : nowStr;

      await txn.insert(
        'transactions',
        {
          'id': txId,
          'farmer_id': savedFarmer.id,
          'farmer_name': savedFarmer.name,
          'farmer_whatsapp': farmerWhatsapp.trim().isNotEmpty
              ? farmerWhatsapp.trim()
              : savedFarmer.whatsapp,
          'store_name': store.storeName,
          'store_address': store.storeAddress,
          'store_whatsapp': store.storeWhatsapp,
          'tx_datetime': dateTime.toIso8601String(),
          'tx_date_local': localDate,
          'total_amount': totalAmount,
          'created_at': createdAt,
          'updated_at': nowStr,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [txId],
      );

      for (var i = 0; i < cleanItems.length; i++) {
        final item = cleanItems[i].copyWith(
          id: cleanItems[i].id.isEmpty ? _uuid.v4() : cleanItems[i].id,
          sortOrder: i,
        );
        await txn.insert('transaction_items', item.toDbMap(txId));

        final lowerName = item.name.trim().toLowerCase();
        await txn.rawInsert(
          '''
          INSERT INTO item_catalog (name_lower, display_name, last_unit, last_price, usage_count)
          VALUES (?, ?, ?, ?, 1)
          ON CONFLICT(name_lower) DO UPDATE SET
            display_name = excluded.display_name,
            last_unit = excluded.last_unit,
            last_price = CASE WHEN excluded.last_price > 0 THEN excluded.last_price ELSE item_catalog.last_price END,
            usage_count = item_catalog.usage_count + 1
          ''',
          [lowerName, item.name.trim(), item.unit.trim(), item.price],
        );
      }

      if (existingId == null || existingId.isEmpty) {
        final countRow = await txn.query(
          'settings',
          where: 'key = ?',
          whereArgs: ['transactionsSinceBackup'],
          limit: 1,
        );
        final current = countRow.isNotEmpty
            ? (int.tryParse((countRow.first['value'] as String?) ?? '0') ?? 0)
            : 0;
        await txn.insert(
          'settings',
          {'key': 'transactionsSinceBackup', 'value': '${current + 1}'},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    return NotaTransaction(
      id: txId,
      farmerId: savedFarmer.id,
      farmerName: savedFarmer.name,
      farmerWhatsapp: farmerWhatsapp.trim().isNotEmpty
          ? farmerWhatsapp.trim()
          : savedFarmer.whatsapp,
      storeName: store.storeName,
      storeAddress: store.storeAddress,
      storeWhatsapp: store.storeWhatsapp,
      dateTime: dateTime,
      items: cleanItems,
    );
  }

  Future<void> deleteTransaction(String transactionId) async {
    final db = await _db.database;
    await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  Future<List<NotaTransaction>> getTransactions({
    String? farmerId,
    String? startDateLocal,
    String? endDateLocal,
    String? itemSearchQuery,
  }) async {
    final db = await _db.database;
    final whereParts = <String>[];
    final args = <Object?>[];

    if (farmerId != null && farmerId.isNotEmpty) {
      whereParts.add('farmer_id = ?');
      args.add(farmerId);
    }
    if (startDateLocal != null && startDateLocal.isNotEmpty) {
      whereParts.add('tx_date_local >= ?');
      args.add(startDateLocal);
    }
    if (endDateLocal != null && endDateLocal.isNotEmpty) {
      whereParts.add('tx_date_local <= ?');
      args.add(endDateLocal);
    }

    final txRows = await db.query(
      'transactions',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'tx_datetime DESC',
    );

    if (txRows.isEmpty) return [];

    final txIds = txRows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(txIds.length, '?').join(',');
    final itemRows = await db.query(
      'transaction_items',
      where: 'transaction_id IN ($placeholders)',
      whereArgs: txIds,
      orderBy: 'sort_order ASC',
    );

    final itemsByTx = <String, List<NotaItem>>{};
    for (final row in itemRows) {
      final txId = row['transaction_id'] as String;
      itemsByTx.putIfAbsent(txId, () => []).add(NotaItem.fromDbMap(row));
    }

    final query = itemSearchQuery?.trim().toLowerCase() ?? '';
    final result = <NotaTransaction>[];
    for (final r in txRows) {
      final id = r['id'] as String;
      final items = itemsByTx[id] ?? const <NotaItem>[];
      if (query.isNotEmpty) {
        final matchItem = items.any((i) => i.name.toLowerCase().contains(query));
        final matchFarmer =
            (r['farmer_name'] as String).toLowerCase().contains(query);
        if (!matchItem && !matchFarmer) continue;
      }
      result.add(
        NotaTransaction(
          id: id,
          farmerId: r['farmer_id'] as String,
          farmerName: r['farmer_name'] as String,
          farmerWhatsapp: (r['farmer_whatsapp'] as String?) ?? '',
          storeName: (r['store_name'] as String?) ?? '',
          storeAddress: (r['store_address'] as String?) ?? '',
          storeWhatsapp: (r['store_whatsapp'] as String?) ?? '',
          dateTime: DateTime.parse(r['tx_datetime'] as String),
          items: items,
        ),
      );
    }
    return result;
  }

  Future<DashboardStats> getDashboardStats() async {
    final allTx = await getTransactions();
    final now = DateTime.now();
    final todayKey = AppFormatters.localDateKey(now);
    final monthPrefix = AppFormatters.localMonthKey(now);

    final last7 = <String, double>{};
    for (var i = 6; i >= 0; i--) {
      final day = now.subtract(Duration(days: i));
      last7[AppFormatters.localDateKey(day)] = 0;
    }

    double totalOmzet = 0;
    var trxToday = 0;
    final monthlyByFarmer = <String, double>{};

    for (final trx in allTx) {
      final total = trx.totalAmount;
      totalOmzet += total;

      final localKey = AppFormatters.localDateKey(trx.dateTime);
      if (localKey == todayKey) {
        trxToday++;
      }
      if (AppFormatters.localMonthKey(trx.dateTime) == monthPrefix) {
        monthlyByFarmer[trx.farmerName] =
            (monthlyByFarmer[trx.farmerName] ?? 0) + total;
      }
      if (last7.containsKey(localKey)) {
        last7[localKey] = last7[localKey]! + total;
      }
    }

    var bestFarmer = '-';
    double maxMonthly = 0;
    for (final entry in monthlyByFarmer.entries) {
      if (entry.value > maxMonthly) {
        maxMonthly = entry.value;
        bestFarmer = entry.key;
      }
    }

    return DashboardStats(
      totalOmzet: totalOmzet,
      trxTodayCount: trxToday,
      bestFarmerThisMonth: bestFarmer,
      last7DaysTotals: last7,
    );
  }

  Future<DailyAdminSummary> getDailySummary(DateTime date) async {
    final dateKey = AppFormatters.localDateKey(date);
    final txs = await getTransactions(
      startDateLocal: dateKey,
      endDateLocal: dateKey,
    );
    final grouped = <String, NotaItem>{};
    double totalOmzet = 0;

    for (final trx in txs) {
      totalOmzet += trx.totalAmount;
      for (final item in trx.items) {
        final key =
            '${item.name.trim().toLowerCase()}|${item.unit.trim().toLowerCase()}|${item.price.round()}';
        final existing = grouped[key];
        if (existing == null) {
          grouped[key] = item;
        } else {
          grouped[key] = existing.copyWith(qty: existing.qty + item.qty);
        }
      }
    }

    final list = grouped.values.toList()
      ..sort((a, b) => b.subtotal.compareTo(a.subtotal));

    return DailyAdminSummary(
      dateKey: dateKey,
      transactionCount: txs.length,
      totalOmzet: totalOmzet,
      groupedCommodities: list,
    );
  }

  Future<String> exportBackupJson() async {
    final settings = await loadSettings();
    final farmers = await getFarmers();
    final txs = await getTransactions();

    final payload = {
      'app': 'nota_petani',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'storeName': settings.storeName,
        'storeAddress': settings.storeAddress,
        'storeWhatsapp': settings.storeWhatsapp,
      },
      'farmers': farmers.map((f) => f.toDbMap()).toList(),
      'transactions': txs
          .map(
            (t) => {
              'id': t.id,
              'farmerName': t.farmerName,
              'farmerWhatsapp': t.farmerWhatsapp,
              'storeName': t.storeName,
              'storeAddress': t.storeAddress,
              'storeWhatsapp': t.storeWhatsapp,
              'dateTime': t.dateTime.toIso8601String(),
              'items': t.items
                  .map(
                    (i) => {
                      'id': i.id,
                      'name': i.name,
                      'qty': i.qty,
                      'unit': i.unit,
                      'price': i.price,
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
    };

    await saveSettings(settings.copyWith(transactionsSinceBackup: 0));
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Supports restoring both v2 Flutter backups AND legacy v1 Web PWA (`nota58_petani`) backups!
  Future<int> importBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Format file backup tidak valid.');
    }

    final db = await _db.database;
    var importedCount = 0;

    // Case A: v2 Flutter backup
    if (decoded['schemaVersion'] == 2 && decoded['transactions'] is List) {
      final currentSettings = await loadSettings();
      final sMap = decoded['settings'] as Map<String, dynamic>?;
      final nextSettings = currentSettings.copyWith(
        storeName: (sMap?['storeName'] as String?) ?? currentSettings.storeName,
        storeAddress:
            (sMap?['storeAddress'] as String?) ?? currentSettings.storeAddress,
        storeWhatsapp:
            (sMap?['storeWhatsapp'] as String?) ?? currentSettings.storeWhatsapp,
        transactionsSinceBackup: 0,
      );

      await db.transaction((txn) async {
        await txn.delete('transaction_items');
        await txn.delete('transactions');
        await txn.delete('farmers');
        await txn.delete('item_catalog');
      });

      await saveSettings(nextSettings);

      for (final rawTx in (decoded['transactions'] as List)) {
        if (rawTx is! Map<String, dynamic>) continue;
        final items = ((rawTx['items'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(
              (i) => NotaItem(
                id: (i['id'] as String?) ?? _uuid.v4(),
                name: (i['name'] as String?) ?? '',
                qty: (i['qty'] as num?)?.toDouble() ?? 0,
                unit: (i['unit'] as String?) ?? 'Kg',
                price: (i['price'] as num?)?.toDouble() ?? 0,
              ),
            )
            .toList();

        await saveTransaction(
          existingId: rawTx['id'] as String?,
          farmerName: (rawTx['farmerName'] as String?) ?? 'Petani',
          farmerWhatsapp: (rawTx['farmerWhatsapp'] as String?) ?? '',
          store: StoreSettings(
            storeName: (rawTx['storeName'] as String?) ?? nextSettings.storeName,
            storeAddress:
                (rawTx['storeAddress'] as String?) ?? nextSettings.storeAddress,
            storeWhatsapp:
                (rawTx['storeWhatsapp'] as String?) ?? nextSettings.storeWhatsapp,
          ),
          dateTime: DateTime.tryParse((rawTx['dateTime'] as String?) ?? '') ??
              DateTime.now(),
          items: items,
        );
        importedCount++;
      }
      await saveSettings(nextSettings.copyWith(transactionsSinceBackup: 0));
      return importedCount;
    }

    // Case B: Legacy Web PWA backup (`nota58_petani` inside localStorage dump)
    if (decoded.containsKey('nota58_petani')) {
      final rawDbStr = decoded['nota58_petani'];
      final legacyDb = rawDbStr is String
          ? jsonDecode(rawDbStr) as Map<String, dynamic>
          : rawDbStr as Map<String, dynamic>;

      final currentSettings = await loadSettings();
      final nextSettings = currentSettings.copyWith(
        storeName: (decoded['conf_nama'] as String?) ?? currentSettings.storeName,
        storeAddress:
            (decoded['conf_alamat'] as String?) ?? currentSettings.storeAddress,
        storeWhatsapp:
            (decoded['conf_telp'] as String?) ?? currentSettings.storeWhatsapp,
        transactionsSinceBackup: 0,
      );

      await db.transaction((txn) async {
        await txn.delete('transaction_items');
        await txn.delete('transactions');
        await txn.delete('farmers');
        await txn.delete('item_catalog');
      });
      await saveSettings(nextSettings);

      for (final entry in legacyDb.entries) {
        if (entry.key == 'Admin') continue;
        final list = entry.value;
        if (list is! List) continue;
        for (final rawTx in list) {
          if (rawTx is! Map<String, dynamic>) continue;
          final items = ((rawTx['barang'] as List?) ?? [])
              .whereType<Map<String, dynamic>>()
              .map(
                (b) => NotaItem(
                  id: _uuid.v4(),
                  name: (b['nama'] as String?) ?? '',
                  qty: AppFormatters.parseQty('${b['qty'] ?? '0'}'),
                  unit: (b['satuan'] as String?) ?? 'Kg',
                  price: AppFormatters.parsePrice('${b['harga'] ?? '0'}'),
                ),
              )
              .toList();

          await saveTransaction(
            farmerName: (rawTx['petani'] as String?) ?? entry.key,
            farmerWhatsapp: (rawTx['noWAPetani'] as String?) ?? '',
            store: StoreSettings(
              storeName: (rawTx['nama'] as String?) ?? nextSettings.storeName,
              storeAddress:
                  (rawTx['alamat'] as String?) ?? nextSettings.storeAddress,
              storeWhatsapp:
                  (rawTx['telp'] as String?) ?? nextSettings.storeWhatsapp,
            ),
            dateTime:
                DateTime.tryParse((rawTx['tanggal'] as String?) ?? '') ??
                    DateTime.now(),
            items: items,
          );
          importedCount++;
        }
      }
      await saveSettings(nextSettings.copyWith(transactionsSinceBackup: 0));
      return importedCount;
    }

    throw const FormatException('Struktur JSON backup tidak dikenali.');
  }
}
