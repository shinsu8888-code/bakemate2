import '../core/utils.dart';

/// 레시피 구성 재료 1줄
class RecipeItem {
  RecipeItem({
    required this.ingredientId,
    required this.quantity, // baseUnit 기준 사용량
    this.ingredientNameSnapshot = '',
    this.baseUnitSnapshot = '',
  });

  String ingredientId;
  double quantity;
  String ingredientNameSnapshot;
  String baseUnitSnapshot;

  Map<String, dynamic> toJson() => {
    'ingredientId': ingredientId,
    'quantity': quantity,
    'ingredientNameSnapshot': ingredientNameSnapshot,
    'baseUnitSnapshot': baseUnitSnapshot,
  };

  factory RecipeItem.fromJson(Map<String, dynamic> json) => RecipeItem(
    ingredientId: toStr(json['ingredientId']),
    quantity: toDouble(json['quantity']),
    ingredientNameSnapshot: toStr(json['ingredientNameSnapshot']),
    baseUnitSnapshot: toStr(json['baseUnitSnapshot']),
  );
}

/// 제품 레시피 (1배치 기준)
class Recipe {
  Recipe({
    required this.id,
    required this.productId,
    this.name = '',
    this.batchYield = 1, // 1배치 생산량 (개)
    this.lossRate = 0, // 손실/폐기율 %
    this.laborCost = 0, // 1배치 인건비
    this.overheadCost = 0, // 1배치 경비(전기/포장 등)
    this.memo = '',
    List<RecipeItem>? items,
    DateTime? updatedAt,
  }) : items = items ?? <RecipeItem>[],
       updatedAt = updatedAt ?? DateTime.now();

  final String id;
  final String productId;
  String name;
  double batchYield;
  double lossRate;
  double laborCost;
  double overheadCost;
  String memo;
  List<RecipeItem> items;
  DateTime updatedAt;

  /// 손실률을 반영한 실질 생산량 (1배치)
  double get effectiveYield {
    final rate = lossRate.clamp(0, 99.9) / 100.0;
    return batchYield * (1 - rate);
  }

  bool get isValid =>
      items.isNotEmpty &&
      items.any((e) => e.quantity > 0) &&
      effectiveYield > 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'name': name,
    'batchYield': batchYield,
    'lossRate': lossRate,
    'laborCost': laborCost,
    'overheadCost': overheadCost,
    'memo': memo,
    'items': items.map((e) => e.toJson()).toList(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: toStr(json['id'], newId('r_')),
    productId: toStr(json['productId']),
    name: toStr(json['name']),
    batchYield: toDouble(json['batchYield'], 1),
    lossRate: toDouble(json['lossRate']),
    laborCost: toDouble(json['laborCost']),
    overheadCost: toDouble(json['overheadCost']),
    memo: toStr(json['memo']),
    items: safeList(
      json['items'],
    ).map((e) => RecipeItem.fromJson(safeMap(e))).toList(),
    updatedAt: DateTime.tryParse(toStr(json['updatedAt'])) ?? DateTime.now(),
  );

  Recipe copy() => Recipe(
    id: id,
    productId: productId,
    name: name,
    batchYield: batchYield,
    lossRate: lossRate,
    laborCost: laborCost,
    overheadCost: overheadCost,
    memo: memo,
    items: items
        .map(
          (e) => RecipeItem(
            ingredientId: e.ingredientId,
            quantity: e.quantity,
            ingredientNameSnapshot: e.ingredientNameSnapshot,
            baseUnitSnapshot: e.baseUnitSnapshot,
          ),
        )
        .toList(),
    updatedAt: DateTime.now(),
  );
}
