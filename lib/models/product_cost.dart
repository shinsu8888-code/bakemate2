/// 재료 1개가 제품 원가에 기여하는 금액 상세
class CostLine {
  CostLine({
    required this.ingredientId,
    required this.ingredientName,
    required this.unitLabel,
    required this.quantity,
    required this.unitCost,
    required this.status,
  });

  final String ingredientId;
  final String ingredientName;
  final String unitLabel;
  final double quantity;
  final double unitCost;

  /// ok / no_cost / missing
  final String status;

  double get amount => quantity * unitCost;

  bool get hasCost => unitCost > 0 && status == 'ok';

  bool get isMissing => status == 'missing';
}

/// 제품 1개당 원가 분석 결과
class ProductCost {
  ProductCost({
    required this.productId,
    required this.productName,
    required this.sellingPrice,
    required this.hasRecipe,
    this.batchMaterialCost = 0,
    this.laborCost = 0,
    this.overheadCost = 0,
    this.batchYield = 0,
    this.lossRate = 0,
    this.effectiveYield = 0,
    List<CostLine>? lines,
    List<String>? warnings,
  }) : lines = lines ?? <CostLine>[],
       warnings = warnings ?? <String>[];

  final String productId;
  final String productName;
  final int sellingPrice;
  final bool hasRecipe;

  final double batchMaterialCost;
  final double laborCost;
  final double overheadCost;
  final double batchYield;
  final double lossRate;
  final double effectiveYield;

  final List<CostLine> lines;
  final List<String> warnings;

  /// 1배치 총 원가 (재료 + 인건비 + 경비)
  double get batchCost => batchMaterialCost + laborCost + overheadCost;

  /// 개당 재료비
  double get unitMaterialCost =>
      effectiveYield > 0 ? batchMaterialCost / effectiveYield : 0;

  /// 개당 인건비
  double get unitLaborCost =>
      effectiveYield > 0 ? laborCost / effectiveYield : 0;

  /// 개당 경비
  double get unitOverheadCost =>
      effectiveYield > 0 ? overheadCost / effectiveYield : 0;

  /// 개당 총 원가
  double get unitCost => unitMaterialCost + unitLaborCost + unitOverheadCost;

  /// 개당 마진 (판매가 - 원가)
  double get unitMargin => sellingPrice - unitCost;

  /// 마진율 %
  double get marginRate =>
      sellingPrice > 0 ? (unitMargin / sellingPrice) * 100 : 0;

  /// 원가율 %
  double get costRate => sellingPrice > 0 ? (unitCost / sellingPrice) * 100 : 0;

  /// 레시피는 있으나 단가 미등록 재료가 있는지
  bool get hasIncompleteCost =>
      lines.any((l) => l.isMissing || l.status == 'no_cost');
}
