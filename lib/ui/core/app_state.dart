import 'package:flutter/foundation.dart';

import '../../data/repositories/nota_repository.dart';
import '../../domain/models/farmer.dart';
import '../../domain/models/nota_item.dart';
import '../../domain/models/nota_transaction.dart';
import '../../domain/models/store_settings.dart';

class AppState extends ChangeNotifier {
  AppState({NotaRepository? repository})
      : _repo = repository ?? NotaRepository();

  final NotaRepository _repo;

  StoreSettings _settings = const StoreSettings();
  List<Farmer> _farmers = const [];
  List<CatalogItemSuggestion> _catalog = const [];
  DashboardStats _stats = const DashboardStats(
    totalOmzet: 0,
    trxTodayCount: 0,
    bestFarmerThisMonth: '-',
    last7DaysTotals: {},
  );

  bool _loading = true;
  int _tabIndex = 0;
  int _dataRevision = 0;
  NotaTransaction? _editingTransaction;

  StoreSettings get settings => _settings;
  List<Farmer> get farmers => _farmers;
  List<CatalogItemSuggestion> get catalog => _catalog;
  DashboardStats get stats => _stats;
  bool get loading => _loading;
  int get tabIndex => _tabIndex;
  int get dataRevision => _dataRevision;
  NotaTransaction? get editingTransaction => _editingTransaction;

  NotaRepository get repository => _repo;

  Future<void> init() async {
    _loading = true;
    notifyListeners();
    await refreshAll();
    _loading = false;
    notifyListeners();
  }

  Future<void> refreshAll() async {
    _settings = await _repo.loadSettings();
    _farmers = await _repo.getFarmers();
    _catalog = await _repo.getCatalogSuggestions();
    _stats = await _repo.getDashboardStats();
    _dataRevision++;
    notifyListeners();
  }

  void setTab(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index;
    notifyListeners();
  }

  void startEditing(NotaTransaction trx) {
    _editingTransaction = trx;
    _tabIndex = 0;
    notifyListeners();
  }

  void clearEditing() {
    _editingTransaction = null;
    notifyListeners();
  }

  Future<void> updateSettings(StoreSettings next) async {
    _settings = next;
    await _repo.saveSettings(next);
    notifyListeners();
  }

  Future<NotaTransaction> saveTransaction({
    String? existingId,
    required String farmerName,
    required String farmerWhatsapp,
    required DateTime dateTime,
    required List<NotaItem> items,
  }) async {
    final saved = await _repo.saveTransaction(
      existingId: existingId,
      farmerName: farmerName,
      farmerWhatsapp: farmerWhatsapp,
      store: _settings,
      dateTime: dateTime,
      items: items,
    );
    _editingTransaction = null;
    await refreshAll();
    return saved;
  }

  Future<void> deleteTransaction(String id) async {
    if (_editingTransaction?.id == id) {
      _editingTransaction = null;
    }
    await _repo.deleteTransaction(id);
    await refreshAll();
  }
}
