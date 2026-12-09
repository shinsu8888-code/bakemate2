import '../core/utils.dart';

/// 재료 마스터
/// - 재고와 단가는 모두 [baseUnit] 기준으로 저장한다. (예: g, ml, 개)
/// - [purchaseUnit]은 입력 편의를 위한 단위 (예: kg, L, 봉지)
/// - [conversionFactor]: 1 purchaseUnit == conversionFactor baseUnit (예: 1kg == 1000g)
class Ingredient {
  Ingredient({
    required this.id,
    required this.name,
    required this.baseUnit,
    this.purchaseUnit = '',
    this.conversionFactor = 1,
    this.currentStock = 0,
    this.avgUnitCost = 0,
    this.safetyStock = 0,
    this.supplier = '',
    this.category = '기타',
    this.isActive = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  String baseUnit; // g / ml / 개
  String purchaseUnit; // kg / L / 봉지
  double conversionFactor;
  double currentStock; // baseUnit 기준 현재고
  double avgUnitCost; // baseUnit 1단위당 이동평균 단가
  double safetyStock;
  String supplier;
  String category;
  bool isActive;
  final DateTime createdAt;

  /// 구매 단위 기준 단가 (예: 1kg 당 얼마)
  double get purchaseUnitCost => avgUnitCost * conversionFactor;

  /// 재고 금액
  double get stockValue => currentStock * avgUnitCost;

  /// 안전재고 미달 여부
  bool get isLowStock => safetyStock > 0 && currentStock <= safetyStock;

  String get unitLabel {
    if (purchaseUnit.isEmpty || conversionFactor <= 1) return baseUnit;
    return '$purchaseUnit(${formatQty(conversionFactor)}$baseUnit)';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'baseUnit': baseUnit,
    'purchaseUnit': purchaseUnit,
    'conversionFactor': conversionFactor,
    'currentStock': currentStock,
    'avgUnitCost': avgUnitCost,
    'safetyStock': safetyStock,
    'supplier': supplier,
    'category': category,
    'isActive': isActive,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Ingredient.fromJson(Map<String, dynamic> json) => Ingredient(
    id: toStr(json['id'], newId('i_')),
    name: toStr(json['name'], '이름없음'),
    baseUnit: toStr(json['baseUnit'], 'g'),
    purchaseUnit: toStr(json['purchaseUnit']),
    conversionFactor: toDouble(json['conversionFactor'], 1),
    currentStock: toDouble(json['currentStock']),
    avgUnitCost: toDouble(json['avgUnitCost']),
    safetyStock: toDouble(json['safetyStock']),
    supplier: toStr(json['supplier']),
    category: toStr(json['category'], '기타'),
    isActive: toBool(json['isActive'], true),
    createdAt: DateTime.tryParse(toStr(json['createdAt'])) ?? DateTime.now(),
  );

  Ingredient copyWith({
    String? name,
    String? baseUnit,
    String? purchaseUnit,
    double? conversionFactor,
    double? currentStock,
    double? avgUnitCost,
    double? safetyStock,
    String? supplier,
    String? category,
    bool? isActive,
  }) => Ingredient(
    id: id,
    name: name ?? this.name,
    baseUnit: baseUnit ?? this.baseUnit,
    purchaseUnit: purchaseUnit ?? this.purchaseUnit,
    conversionFactor: conversionFactor ?? this.conversionFactor,
    currentStock: currentStock ?? this.currentStock,
    avgUnitCost: avgUnitCost ?? this.avgUnitCost,
    safetyStock: safetyStock ?? this.safetyStock,
    supplier: supplier ?? this.supplier,
    category: category ?? this.category,
    isActive: isActive ?? this.isActive,
    createdAt: createdAt,
  );
}

enum LedgerType {
  inbound, // 입고
  outbound, // 출고(사용)
  adjust; // 실사 조정

  String get label => switch (this) {
    LedgerType.inbound => '입고',
    LedgerType.outbound => '출고',
    LedgerType.adjust => '실사조정',
  };

  static LedgerType parse(String? v) => switch (v) {
    'outbound' => LedgerType.outbound,
    'adjust' => LedgerType.adjust,
    _ => LedgerType.inbound,
  };
}

/// 재료 입고 원장 (거래 1건)
class PurchaseEntry {
  PurchaseEntry({
    required this.id,
    required this.ingredientId,
    required this.date,
    required this.type,
    required this.quantity, // 거래 수량 (baseUnit 기준)
    required this.unitCost, // 거래 시점 baseUnit 1단위 단가
    this.supplier = '',
    this.memo = '',
    this.inputQuantity = 0, // 사용자가 입력한 수량 (구매단위 기준, 참고용)
    this.inputUnit = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final String ingredientId;
  final DateTime date;
  final LedgerType type;
  final double quantity;
  final double unitCost;
  final String supplier;
  final String memo;
  final double inputQuantity;
  final String inputUnit;
  final DateTime createdAt;
  double get amount => quantity * unitCost;

  Map<String, dynamic> toJson() => {
    'id': id,
    'ingredientId': ingredientId,
    'date': date.toIso8601String(),
    'type': type.name,
    'quantity': quantity,
    'unitCost': unitCost,
    'supplier': supplier,
    'memo': memo,
    'inputQuantity': inputQuantity,
    'inputUnit': inputUnit,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PurchaseEntry.fromJson(Map<String, dynamic> json) => PurchaseEntry(
    id: toStr(json['id'], newId('pe_')),
    ingredientId: toStr(json['ingredientId']),
    date: DateTime.tryParse(toStr(json['date'])) ?? DateTime.now(),
    type: LedgerType.parse(toStr(json['type'])),
    quantity: toDouble(json['quantity']),
    unitCost: toDouble(json['unitCost']),
    supplier: toStr(json['supplier']),
    memo: toStr(json['memo']),
    inputQuantity: toDouble(json['inputQuantity']),
    inputUnit: toStr(json['inputUnit']),
    createdAt: DateTime.tryParse(toStr(json['createdAt'])) ?? DateTime.now(),
  );
}
