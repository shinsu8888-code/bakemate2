import 'package:hive_flutter/hive_flutter.dart';

import '../core/utils.dart';
import '../models/daily_record.dart';
import '../models/ingredient.dart';
import '../models/product.dart';
import '../models/recipe.dart';

/// Hive 기반 영속 저장소.
/// 모든 엔티티를 JSON Map 으로 저장해 스키마 변경에 유연하게 대응한다.
class AppRepository {
  static const _boxProducts = 'products';
  static const _boxIngredients = 'ingredients';
  static const _boxLedger = 'ledger';
  static const _boxRecipes = 'recipes';
  static const _boxDaily = 'daily';
  static const _boxMeta = 'meta';

  late Box _products;
  late Box _ingredients;
  late Box _ledger;
  late Box _recipes;
  late Box _daily;
  late Box _meta;

  final List<Product> products = [];
  final List<Ingredient> ingredients = [];
  final List<PurchaseEntry> ledger = [];
  final List<Recipe> recipes = [];
  final List<DailyRecord> dailyRecords = [];

  bool get hasData => products.isNotEmpty;

  Future<void> init({bool seed = true, String? overridePath}) async {
    if (overridePath != null) {
      Hive.init(overridePath);
    } else {
      await Hive.initFlutter();
    }
    _products = await Hive.openBox(_boxProducts);
    _ingredients = await Hive.openBox(_boxIngredients);
    _ledger = await Hive.openBox(_boxLedger);
    _recipes = await Hive.openBox(_boxRecipes);
    _daily = await Hive.openBox(_boxDaily);
    _meta = await Hive.openBox(_boxMeta);

    _loadAll();

    if (seed && _meta.get('seeded_v2') != true) {
      if (products.isEmpty) await _seedSampleData();
      await _meta.put('seeded_v2', true);
    }
  }

  void _loadAll() {
    products
      ..clear()
      ..addAll(
        _products.values.map((e) => Product.fromJson(safeMap(e))).toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
      );

    ingredients
      ..clear()
      ..addAll(
        _ingredients.values.map((e) => Ingredient.fromJson(safeMap(e))).toList()
          ..sort((a, b) => a.name.compareTo(b.name)),
      );

    ledger
      ..clear()
      ..addAll(
        _ledger.values.map((e) => PurchaseEntry.fromJson(safeMap(e))).toList()
          ..sort((a, b) => b.date.compareTo(a.date)),
      );

    recipes
      ..clear()
      ..addAll(
        _recipes.values.map((e) => Recipe.fromJson(safeMap(e))).toList(),
      );

    dailyRecords
      ..clear()
      ..addAll(
        _daily.values.map((e) => DailyRecord.fromJson(safeMap(e))).toList()
          ..sort((a, b) => b.dateKey.compareTo(a.dateKey)),
      );
  }

  // ---------------- Products ----------------

  Future<void> saveProduct(Product p) async {
    final idx = products.indexWhere((e) => e.id == p.id);
    if (idx >= 0) {
      products[idx] = p;
    } else {
      products.add(p);
    }
    await _products.put(p.id, p.toJson());
  }

  Future<void> deleteProduct(String id) async {
    products.removeWhere((e) => e.id == id);
    await _products.delete(id);
    final recipe = recipeForProduct(id);
    if (recipe != null) await deleteRecipe(recipe.id);
  }

  List<Product> get activeProducts =>
      products.where((e) => e.isActive).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<Product> get inactiveProducts =>
      products.where((e) => !e.isActive).toList();

  Product? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  // ---------------- Ingredients ----------------

  Future<void> saveIngredient(Ingredient i) async {
    final idx = ingredients.indexWhere((e) => e.id == i.id);
    if (idx >= 0) {
      ingredients[idx] = i;
    } else {
      ingredients.add(i);
    }
    ingredients.sort((a, b) => a.name.compareTo(b.name));
    await _ingredients.put(i.id, i.toJson());
  }

  Future<void> deleteIngredient(String id) async {
    ingredients.removeWhere((e) => e.id == id);
    await _ingredients.delete(id);
    final related = ledger.where((e) => e.ingredientId == id).toList();
    for (final e in related) {
      ledger.remove(e);
      await _ledger.delete(e.id);
    }
    for (final r in recipes) {
      final before = r.items.length;
      r.items.removeWhere((item) => item.ingredientId == id);
      if (r.items.length != before) await saveRecipe(r);
    }
  }

  Ingredient? ingredientById(String id) {
    for (final i in ingredients) {
      if (i.id == id) return i;
    }
    return null;
  }

  List<Ingredient> get activeIngredients =>
      ingredients.where((e) => e.isActive).toList();

  List<Ingredient> get lowStockIngredients =>
      ingredients.where((e) => e.isActive && e.isLowStock).toList();

  // ---------------- Ledger (이동평균 단가 엔진) ----------------

  List<PurchaseEntry> ledgerFor(String ingredientId) =>
      ledger.where((e) => e.ingredientId == ingredientId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// 입고/출고/조정을 원장에 반영하고 재료의 재고·이동평균단가를 재계산한다.
  Future<void> addLedgerEntry(PurchaseEntry entry) async {
    final ingredient = ingredientById(entry.ingredientId);
    if (ingredient == null) return;

    ledger.insert(0, entry);
    await _ledger.put(entry.id, entry.toJson());

    await _recalculateIngredient(ingredient);
  }

  Future<void> deleteLedgerEntry(String id) async {
    final entry = ledger.firstWhere(
      (e) => e.id == id,
      orElse: () => PurchaseEntry(
        id: '',
        ingredientId: '',
        date: DateTime.now(),
        type: LedgerType.inbound,
        quantity: 0,
        unitCost: 0,
      ),
    );
    if (entry.id.isEmpty) return;

    ledger.removeWhere((e) => e.id == id);
    await _ledger.delete(id);

    final ingredient = ingredientById(entry.ingredientId);
    if (ingredient != null) await _recalculateIngredient(ingredient);
  }

  /// 원장 전체를 시간순으로 재생하며 재고와 이동평균단가를 다시 계산한다.
  Future<void> _recalculateIngredient(Ingredient ingredient) async {
    final history =
        ledgerFor(ingredient.id)
            .where(
              (e) =>
                  e.type == LedgerType.inbound ||
                  e.type == LedgerType.outbound ||
                  e.type == LedgerType.adjust,
            )
            .toList()
          ..sort((a, b) {
            final byDate = a.date.compareTo(b.date);
            if (byDate != 0) return byDate;
            return a.createdAt.compareTo(b.createdAt);
          });

    double stock = 0;
    double avg = 0;

    for (final e in history) {
      switch (e.type) {
        case LedgerType.inbound:
          final newStock = stock + e.quantity;
          if (newStock > 0) {
            avg = ((stock * avg) + (e.quantity * e.unitCost)) / newStock;
          }
          stock = newStock;
          break;
        case LedgerType.outbound:
          stock = stock - e.quantity;
          if (stock < 0) stock = 0;
          break;
        case LedgerType.adjust:
          // 실사 수량으로 맞춘다. 단가는 유지.
          stock = e.quantity;
          if (e.unitCost > 0) avg = e.unitCost;
          break;
      }
    }

    ingredient.currentStock = stock;
    ingredient.avgUnitCost = avg;
    await saveIngredient(ingredient);
  }

  // ---------------- Recipes ----------------

  Future<void> saveRecipe(Recipe r) async {
    r.updatedAt = DateTime.now();
    final idx = recipes.indexWhere((e) => e.id == r.id);
    if (idx >= 0) {
      recipes[idx] = r;
    } else {
      recipes.add(r);
    }
    await _recipes.put(r.id, r.toJson());
  }

  Future<void> deleteRecipe(String id) async {
    recipes.removeWhere((e) => e.id == id);
    await _recipes.delete(id);
  }

  Recipe? recipeForProduct(String productId) {
    final matched = recipes.where((e) => e.productId == productId).toList();
    if (matched.isEmpty) return null;
    matched.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return matched.first;
  }

  // ---------------- Daily records ----------------

  DailyRecord recordFor(String dateKey, {bool createIfMissing = false}) {
    final existing = dailyRecords.where((e) => e.dateKey == dateKey);
    if (existing.isNotEmpty) return existing.first;
    final created = DailyRecord(dateKey: dateKey);
    if (createIfMissing) dailyRecords.add(created);
    return created;
  }

  DailyRecord? recordOrNull(String dateKey) {
    for (final r in dailyRecords) {
      if (r.dateKey == dateKey) return r;
    }
    return null;
  }

  Future<void> saveRecord(DailyRecord record) async {
    record.updatedAt = DateTime.now();
    if (!dailyRecords.any((e) => e.dateKey == record.dateKey)) {
      dailyRecords.add(record);
    }
    dailyRecords.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    await _daily.put(record.dateKey, record.toJson());
  }

  // ---------------- Meta ----------------

  bool isDateLocked(String dateKey) => recordOrNull(dateKey)?.locked ?? false;

  Future<void> setDateLocked(String dateKey, bool locked) async {
    final record = recordFor(dateKey, createIfMissing: true);
    record.locked = locked;
    await saveRecord(record);
  }

  // ---------------- Export / Import ----------------

  Map<String, dynamic> exportAll() => {
    'version': 2,
    'exportedAt': DateTime.now().toIso8601String(),
    'products': products.map((e) => e.toJson()).toList(),
    'ingredients': ingredients.map((e) => e.toJson()).toList(),
    'ledger': ledger.map((e) => e.toJson()).toList(),
    'recipes': recipes.map((e) => e.toJson()).toList(),
    'daily': dailyRecords.map((e) => e.toJson()).toList(),
  };

  Future<void> importAll(Map<String, dynamic> data) async {
    for (final e in safeList(data['products'])) {
      final p = Product.fromJson(safeMap(e));
      await saveProduct(p);
    }
    for (final e in safeList(data['ingredients'])) {
      final i = Ingredient.fromJson(safeMap(e));
      await saveIngredient(i);
    }
    for (final e in safeList(data['ledger'])) {
      final l = PurchaseEntry.fromJson(safeMap(e));
      if (!ledger.any((x) => x.id == l.id)) {
        ledger.add(l);
        await _ledger.put(l.id, l.toJson());
      }
    }
    for (final e in safeList(data['recipes'])) {
      await saveRecipe(Recipe.fromJson(safeMap(e)));
    }
    for (final e in safeList(data['daily'])) {
      await saveRecord(DailyRecord.fromJson(safeMap(e)));
    }
  }

  Future<void> resetAll() async {
    products.clear();
    ingredients.clear();
    ledger.clear();
    recipes.clear();
    dailyRecords.clear();
    await _products.clear();
    await _ingredients.clear();
    await _ledger.clear();
    await _recipes.clear();
    await _daily.clear();
    await _meta.put('seeded_v2', false);
  }

  // ---------------- 샘플 데이터 ----------------

  Future<void> _seedSampleData() async {
    final now = DateTime.now();
    final today = dateKey(now);

    final flourId = newId('i_');
    final butterId = newId('i_');
    final milkId = newId('i_');
    final saltId = newId('i_');
    final sugarId = newId('i_');
    final yeastId = newId('i_');
    final redBeanId = newId('i_');

    final seedIngredients = <Ingredient>[
      Ingredient(
        id: flourId,
        name: '강력분',
        baseUnit: 'g',
        purchaseUnit: 'kg',
        conversionFactor: 1000,
        currentStock: 25000,
        avgUnitCost: 1.8,
        safetyStock: 5000,
        supplier: '대한제분',
        category: '가루류',
      ),
      Ingredient(
        id: butterId,
        name: '무염버터',
        baseUnit: 'g',
        purchaseUnit: 'kg',
        conversionFactor: 1000,
        currentStock: 8000,
        avgUnitCost: 14.5,
        safetyStock: 2000,
        supplier: '서울유업',
        category: '유지류',
      ),
      Ingredient(
        id: milkId,
        name: '우유',
        baseUnit: 'ml',
        purchaseUnit: 'L',
        conversionFactor: 1000,
        currentStock: 12000,
        avgUnitCost: 1.6,
        safetyStock: 3000,
        supplier: '서울유업',
        category: '유제품',
      ),
      Ingredient(
        id: saltId,
        name: '천일염',
        baseUnit: 'g',
        purchaseUnit: 'kg',
        conversionFactor: 1000,
        currentStock: 3000,
        avgUnitCost: 1.2,
        safetyStock: 500,
        supplier: '신안소금',
        category: '조미료',
      ),
      Ingredient(
        id: sugarId,
        name: '설탕',
        baseUnit: 'g',
        purchaseUnit: 'kg',
        conversionFactor: 1000,
        currentStock: 6000,
        avgUnitCost: 1.5,
        safetyStock: 1000,
        supplier: '제일제당',
        category: '조미료',
      ),
      Ingredient(
        id: yeastId,
        name: '드라이이스트',
        baseUnit: 'g',
        purchaseUnit: '봉지',
        conversionFactor: 500,
        currentStock: 1200,
        avgUnitCost: 22,
        safetyStock: 200,
        supplier: '베이킹마트',
        category: '발효제',
      ),
      Ingredient(
        id: redBeanId,
        name: '팥앙금',
        baseUnit: 'g',
        purchaseUnit: 'kg',
        conversionFactor: 1000,
        currentStock: 5000,
        avgUnitCost: 6.5,
        safetyStock: 1500,
        supplier: '한과명가',
        category: '충전류',
      ),
    ];
    for (final i in seedIngredients) {
      ingredients.add(i);
      await _ingredients.put(i.id, i.toJson());
    }

    final saltBreadId = newId('p_');
    final redBeanBreadId = newId('p_');
    final milkBreadId = newId('p_');
    final tteokBreadId = newId('p_');

    final seedProducts = <Product>[
      Product(id: saltBreadId, name: '소금빵', sellingPrice: 3000, sortOrder: 1),
      Product(
        id: redBeanBreadId,
        name: '단팥빵',
        sellingPrice: 2500,
        sortOrder: 2,
      ),
      Product(id: milkBreadId, name: '우유식빵', sellingPrice: 6500, sortOrder: 3),
      Product(id: tteokBreadId, name: '떡바위빵', sellingPrice: 5500, sortOrder: 4),
    ];
    for (final p in seedProducts) {
      products.add(p);
      await _products.put(p.id, p.toJson());
    }

    // 레시피
    final seedRecipes = <Recipe>[
      Recipe(
        id: newId('r_'),
        productId: saltBreadId,
        name: '소금빵 기본 레시피',
        batchYield: 20,
        lossRate: 3,
        laborCost: 3000,
        overheadCost: 2000,
        items: [
          RecipeItem(
            ingredientId: flourId,
            quantity: 1000,
            ingredientNameSnapshot: '강력분',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: butterId,
            quantity: 250,
            ingredientNameSnapshot: '무염버터',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: milkId,
            quantity: 600,
            ingredientNameSnapshot: '우유',
            baseUnitSnapshot: 'ml',
          ),
          RecipeItem(
            ingredientId: saltId,
            quantity: 20,
            ingredientNameSnapshot: '천일염',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: yeastId,
            quantity: 12,
            ingredientNameSnapshot: '드라이이스트',
            baseUnitSnapshot: 'g',
          ),
        ],
      ),
      Recipe(
        id: newId('r_'),
        productId: redBeanBreadId,
        name: '단팥빵 기본 레시피',
        batchYield: 15,
        lossRate: 2,
        laborCost: 2500,
        overheadCost: 1500,
        items: [
          RecipeItem(
            ingredientId: flourId,
            quantity: 900,
            ingredientNameSnapshot: '강력분',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: sugarId,
            quantity: 90,
            ingredientNameSnapshot: '설탕',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: yeastId,
            quantity: 10,
            ingredientNameSnapshot: '드라이이스트',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: redBeanId,
            quantity: 750,
            ingredientNameSnapshot: '팥앙금',
            baseUnitSnapshot: 'g',
          ),
        ],
      ),
      Recipe(
        id: newId('r_'),
        productId: milkBreadId,
        name: '우유식빵 레시피',
        batchYield: 4,
        lossRate: 5,
        laborCost: 4000,
        overheadCost: 3000,
        items: [
          RecipeItem(
            ingredientId: flourId,
            quantity: 2000,
            ingredientNameSnapshot: '강력분',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: milkId,
            quantity: 1400,
            ingredientNameSnapshot: '우유',
            baseUnitSnapshot: 'ml',
          ),
          RecipeItem(
            ingredientId: butterId,
            quantity: 200,
            ingredientNameSnapshot: '무염버터',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: sugarId,
            quantity: 160,
            ingredientNameSnapshot: '설탕',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: saltId,
            quantity: 30,
            ingredientNameSnapshot: '천일염',
            baseUnitSnapshot: 'g',
          ),
          RecipeItem(
            ingredientId: yeastId,
            quantity: 20,
            ingredientNameSnapshot: '드라이이스트',
            baseUnitSnapshot: 'g',
          ),
        ],
      ),
    ];
    for (final r in seedRecipes) {
      recipes.add(r);
      await _recipes.put(r.id, r.toJson());
    }

    // 입고 원장 샘플
    final seedLedger = <PurchaseEntry>[
      PurchaseEntry(
        id: newId('pe_'),
        ingredientId: flourId,
        date: now.subtract(const Duration(days: 7)),
        type: LedgerType.inbound,
        quantity: 25000,
        unitCost: 1.8,
        supplier: '대한제분',
        inputQuantity: 25,
        inputUnit: 'kg',
        memo: '25kg 1포대',
      ),
      PurchaseEntry(
        id: newId('pe_'),
        ingredientId: butterId,
        date: now.subtract(const Duration(days: 5)),
        type: LedgerType.inbound,
        quantity: 5000,
        unitCost: 14.5,
        supplier: '서울유업',
        inputQuantity: 5,
        inputUnit: 'kg',
      ),
      PurchaseEntry(
        id: newId('pe_'),
        ingredientId: milkId,
        date: now.subtract(const Duration(days: 3)),
        type: LedgerType.inbound,
        quantity: 10000,
        unitCost: 1.6,
        supplier: '서울유업',
        inputQuantity: 10,
        inputUnit: 'L',
      ),
      PurchaseEntry(
        id: newId('pe_'),
        ingredientId: redBeanId,
        date: now.subtract(const Duration(days: 2)),
        type: LedgerType.inbound,
        quantity: 5000,
        unitCost: 6.5,
        supplier: '한과명가',
        inputQuantity: 5,
        inputUnit: 'kg',
      ),
    ];
    for (final e in seedLedger) {
      ledger.add(e);
      await _ledger.put(e.id, e.toJson());
    }

    // 오늘 생산/마감 샘플
    final record = DailyRecord(
      dateKey: today,
      production: {
        saltBreadId: 100,
        redBeanBreadId: 60,
        milkBreadId: 12,
        tteokBreadId: 30,
      },
      remain: {
        saltBreadId: 12,
        redBeanBreadId: 8,
        milkBreadId: 2,
        tteokBreadId: 5,
      },
    );
    dailyRecords.add(record);
    await _daily.put(record.dateKey, record.toJson());
  }
}
