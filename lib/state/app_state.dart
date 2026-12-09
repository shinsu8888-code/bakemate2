import 'package:flutter/foundation.dart';

import '../core/utils.dart' as util;
import '../data/app_repository.dart';
import '../models/daily_record.dart';
import '../models/ingredient.dart';
import '../models/product.dart';
import '../models/recipe.dart';
import '../services/cost_calculator.dart';

/// 앱 전역 상태 (레포지토리 래핑 + 선택 날짜 관리)
class AppState extends ChangeNotifier {
  AppState(this.repo) : _date = DateTime.now();

  final AppRepository repo;
  late CostCalculator calculator;

  DateTime _date;
  DateTime get selectedDate => _date;
  String get dateKey => util.dateKey(_date);

  bool get isLocked => repo.isDateLocked(dateKey);

  void init() {
    calculator = CostCalculator(repo);
  }

  void setDate(DateTime d) {
    _date = DateTime(d.year, d.month, d.day);
    notifyListeners();
  }

  void refresh() => notifyListeners();

  // ---------- Products ----------
  List<Product> get products => repo.products;
  List<Product> get activeProducts => repo.activeProducts;
  List<Product> get inactiveProducts => repo.inactiveProducts;

  Future<void> saveProduct(Product p) async {
    await repo.saveProduct(p);
    notifyListeners();
  }

  Future<void> deleteProduct(String id) async {
    await repo.deleteProduct(id);
    notifyListeners();
  }

  // ---------- Ingredients ----------
  List<Ingredient> get ingredients => repo.ingredients;
  List<Ingredient> get activeIngredients => repo.activeIngredients;
  List<Ingredient> get lowStockIngredients => repo.lowStockIngredients;

  double get totalStockValue =>
      repo.ingredients.fold(0.0, (a, b) => a + b.stockValue);

  Future<void> saveIngredient(Ingredient i) async {
    await repo.saveIngredient(i);
    notifyListeners();
  }

  Future<void> deleteIngredient(String id) async {
    await repo.deleteIngredient(id);
    notifyListeners();
  }

  // ---------- Ledger ----------
  List<PurchaseEntry> get ledger => repo.ledger;
  List<PurchaseEntry> ledgerFor(String ingredientId) =>
      repo.ledgerFor(ingredientId);

  Future<void> addLedgerEntry(PurchaseEntry e) async {
    await repo.addLedgerEntry(e);
    notifyListeners();
  }

  Future<void> deleteLedgerEntry(String id) async {
    await repo.deleteLedgerEntry(id);
    notifyListeners();
  }

  double get totalPurchasesThisMonth {
    final now = DateTime.now();
    return repo.ledger
        .where(
          (e) =>
              e.type == LedgerType.inbound &&
              e.date.year == now.year &&
              e.date.month == now.month,
        )
        .fold(0.0, (a, b) => a + b.amount);
  }

  // ---------- Recipes ----------
  List<Recipe> get recipes => repo.recipes;
  Recipe? recipeForProduct(String productId) =>
      repo.recipeForProduct(productId);

  Future<void> saveRecipe(Recipe r) async {
    await repo.saveRecipe(r);
    notifyListeners();
  }

  Future<void> deleteRecipe(String id) async {
    await repo.deleteRecipe(id);
    notifyListeners();
  }

  // ---------- Daily ----------
  DailyRecord get todayRecord => repo.recordFor(dateKey, createIfMissing: true);

  DailyRecord? get selectedRecord => repo.recordOrNull(dateKey);

  List<DailyRecord> get records => repo.dailyRecords;

  Future<void> saveRecord(DailyRecord r) async {
    await repo.saveRecord(r);
    notifyListeners();
  }

  Future<void> setLocked(String key, bool locked) async {
    await repo.setDateLocked(key, locked);
    notifyListeners();
  }

  // ---------- Cost ----------
  List<Product> get costTargets => repo.activeProducts;

  double revenueOf(DailyRecord? record) {
    if (record == null) return 0;
    double total = 0;
    for (final p in repo.products) {
      final sold = record.salesOf(p.id);
      if (sold > 0) total += sold * p.sellingPrice;
    }
    return total;
  }

  double costOf(DailyRecord? record) {
    if (record == null) return 0;
    double total = 0;
    for (final p in repo.products) {
      final sold = record.salesOf(p.id);
      if (sold > 0) {
        total += calculator.calculate(p).unitCost * sold;
      }
    }
    return total;
  }

  double get avgMarginRate {
    final costs = calculator
        .calculateAll(repo.activeProducts)
        .where((c) => c.hasRecipe && c.effectiveYield > 0)
        .toList();
    if (costs.isEmpty) return 0;
    return costs.fold(0.0, (a, b) => a + b.marginRate) / costs.length;
  }

  int get recipeMissingCount => repo.activeProducts
      .where((p) => repo.recipeForProduct(p.id) == null)
      .length;
}
