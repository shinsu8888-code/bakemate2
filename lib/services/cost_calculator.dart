import '../data/app_repository.dart';
import '../models/ingredient.dart';
import '../models/product.dart';
import '../models/product_cost.dart';

/// 재료 단가(이동평균) + 레시피를 조합해 제품 원가를 계산한다.
class CostCalculator {
  CostCalculator(this.repo);

  final AppRepository repo;

  ProductCost calculate(Product product) {
    final warnings = <String>[];
    final recipe = repo.recipeForProduct(product.id);

    if (recipe == null) {
      return ProductCost(
        productId: product.id,
        productName: product.name,
        sellingPrice: product.sellingPrice,
        hasRecipe: false,
        warnings: const ['레시피가 등록되지 않았습니다.'],
      );
    }

    final lines = <CostLine>[];
    double material = 0;

    for (final item in recipe.items) {
      final ingredient = repo.ingredientById(item.ingredientId);
      if (ingredient == null) {
        lines.add(
          CostLine(
            ingredientId: item.ingredientId,
            ingredientName: item.ingredientNameSnapshot.isEmpty
                ? '삭제된 재료'
                : item.ingredientNameSnapshot,
            unitLabel: item.baseUnitSnapshot,
            quantity: item.quantity,
            unitCost: 0,
            status: 'missing',
          ),
        );
        warnings.add('${item.ingredientNameSnapshot} 재료가 삭제되었습니다.');
        continue;
      }

      final unitCost = ingredient.avgUnitCost;
      final status = unitCost > 0 ? 'ok' : 'no_cost';
      if (unitCost <= 0) {
        warnings.add('${ingredient.name} 단가가 등록되지 않았습니다.');
      }

      lines.add(
        CostLine(
          ingredientId: ingredient.id,
          ingredientName: ingredient.name,
          unitLabel: ingredient.baseUnit,
          quantity: item.quantity,
          unitCost: unitCost,
          status: status,
        ),
      );
      material += item.quantity * unitCost;
    }

    if (recipe.effectiveYield <= 0) {
      warnings.add('배치 생산량(수율)이 0입니다.');
    }

    return ProductCost(
      productId: product.id,
      productName: product.name,
      sellingPrice: product.sellingPrice,
      hasRecipe: true,
      batchMaterialCost: material,
      laborCost: recipe.laborCost,
      overheadCost: recipe.overheadCost,
      batchYield: recipe.batchYield,
      lossRate: recipe.lossRate,
      effectiveYield: recipe.effectiveYield,
      lines: lines,
      warnings: warnings,
    );
  }

  List<ProductCost> calculateAll([List<Product>? products]) {
    final target = products ?? repo.products;
    return target.map(calculate).toList()
      ..sort((a, b) => b.marginRate.compareTo(a.marginRate));
  }

  /// 특정 재료가 오늘 생산분 원가에 미치는 영향 (생산 수량 기반)
  double productionCostFor(String dateKey) {
    final record = repo.recordOrNull(dateKey);
    if (record == null) return 0;

    double total = 0;
    for (final product in repo.products) {
      final qty = record.production[product.id] ?? 0;
      if (qty <= 0) continue;
      final cost = calculate(product);
      total += cost.unitCost * qty;
    }
    return total;
  }

  /// 재료별 예상 소요량 (해당일 생산 계획 기준)
  Map<String, double> requiredIngredientsFor(String dateKey) {
    final record = repo.recordOrNull(dateKey);
    if (record == null) return {};

    final required = <String, double>{};
    for (final product in repo.products) {
      final qty = (record.production[product.id] ?? 0).toDouble();
      if (qty <= 0) continue;
      final recipe = repo.recipeForProduct(product.id);
      if (recipe == null || recipe.effectiveYield <= 0) continue;

      final batches = qty / recipe.effectiveYield;
      for (final item in recipe.items) {
        required.update(
          item.ingredientId,
          (v) => v + item.quantity * batches,
          ifAbsent: () => item.quantity * batches,
        );
      }
    }
    return required;
  }

  Ingredient? ingredientOrNull(String id) => repo.ingredientById(id);
}
