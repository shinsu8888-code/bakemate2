import '../core/utils.dart';

/// 일별 생산 / 마감 기록 (날짜 1건 = 1레코드)
class DailyRecord {
  DailyRecord({
    required this.dateKey,
    Map<String, int>? production,
    Map<String, int>? remain,
    this.productionCost = 0,
    this.locked = false,
    DateTime? updatedAt,
  }) : production = production ?? <String, int>{},
       remain = remain ?? <String, int>{},
       updatedAt = updatedAt ?? DateTime.now();

  /// yyyy-MM-dd
  String dateKey;

  /// productId -> 생산 수량
  Map<String, int> production;

  /// productId -> 마감 잔량
  Map<String, int> remain;

  /// 해당일 생산 원가 합계 (마감 확정 시점 스냅샷)
  double productionCost;

  bool locked;
  DateTime updatedAt;

  int get totalProduction => production.values.fold(0, (a, b) => a + b);

  int get totalRemain => remain.values.fold(0, (a, b) => a + b);

  int get totalSales => totalProduction - totalRemain;

  int salesOf(String productId) =>
      (production[productId] ?? 0) - (remain[productId] ?? 0);

  Map<String, dynamic> toJson() => {
    'dateKey': dateKey,
    'production': production,
    'remain': remain,
    'productionCost': productionCost,
    'locked': locked,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory DailyRecord.fromJson(Map<String, dynamic> json) => DailyRecord(
    dateKey: toStr(json['dateKey']),
    production: safeMap(
      json['production'],
    ).map((k, v) => MapEntry(k, toInt(v))),
    remain: safeMap(json['remain']).map((k, v) => MapEntry(k, toInt(v))),
    productionCost: toDouble(json['productionCost']),
    locked: toBool(json['locked']),
    updatedAt: DateTime.tryParse(toStr(json['updatedAt'])) ?? DateTime.now(),
  );
}
