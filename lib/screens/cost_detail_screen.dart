import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/product_cost.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 제품 1개의 원가 상세 (재료별 기여도 포함)
class CostDetailScreen extends StatelessWidget {
  const CostDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final product = state.products.where((p) => p.id == productId).firstOrNull;

    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('원가 상세')),
        body: const EmptyState(title: '제품을 찾을 수 없습니다'),
      );
    }

    final cost = state.calculator.calculate(product);
    final recipe = state.recipeForProduct(productId);

    return Scaffold(
      appBar: AppBar(title: Text('${product.name} 원가')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          if (!cost.hasRecipe)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.menu_book_outlined,
                      size: 32,
                      color: AppColors.steam,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '레시피가 등록되지 않았습니다',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '레시피 탭에서 이 제품의 재료 사용량과\n수율을 입력하면 원가가 계산됩니다.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.steam,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            // 원가 요약 히어로
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.crust, AppColors.crustDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '개당 원가',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD9C6B4),
                        ),
                      ),
                      const Spacer(),
                      MarginBadge(rate: cost.marginRate),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatWon(cost.unitCost),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1.2,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroCell(
                          label: '판매가',
                          value: formatWon(product.sellingPrice),
                        ),
                      ),
                      Expanded(
                        child: _HeroCell(
                          label: '마진',
                          value: formatWon(cost.unitMargin),
                        ),
                      ),
                      Expanded(
                        child: _HeroCell(
                          label: '원가율',
                          value: formatPercent(cost.costRate),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (cost.warnings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.berry.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.berry.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: cost.warnings
                        .map(
                          (w) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1.5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 13,
                                  color: AppColors.berry,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    w,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      height: 1.45,
                                      color: AppColors.berry,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),

            const SectionHeader(title: '원가 구성', icon: Icons.pie_chart_outline),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    _CostBreakdownRow(
                      label: '재료비',
                      batchValue: cost.batchMaterialCost,
                      unitValue: cost.unitMaterialCost,
                      color: AppColors.crust,
                      totalUnit: cost.unitCost,
                    ),
                    const SizedBox(height: 10),
                    _CostBreakdownRow(
                      label: '인건비',
                      batchValue: cost.laborCost,
                      unitValue: cost.unitLaborCost,
                      color: AppColors.butter,
                      totalUnit: cost.unitCost,
                    ),
                    const SizedBox(height: 10),
                    _CostBreakdownRow(
                      label: '경비',
                      batchValue: cost.overheadCost,
                      unitValue: cost.unitOverheadCost,
                      color: AppColors.sage,
                      totalUnit: cost.unitCost,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1),
                    ),
                    Row(
                      children: [
                        const Text(
                          '배치 총 원가',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.steam,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          formatWon(cost.batchCost),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    if (recipe != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.dough,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: LabeledValue(
                                label: '1배치 생산량',
                                value:
                                    '${formatQty(recipe.batchYield)}${product.unitLabel}',
                                dense: true,
                              ),
                            ),
                            Expanded(
                              child: LabeledValue(
                                label: '손실률',
                                value: '${formatQty(recipe.lossRate)}%',
                                dense: true,
                              ),
                            ),
                            Expanded(
                              child: LabeledValue(
                                label: '실 생산량',
                                value:
                                    '${formatQty(recipe.effectiveYield)}${product.unitLabel}',
                                dense: true,
                                bold: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SectionHeader(
              title: '재료별 원가 기여',
              icon: Icons.egg_alt_outlined,
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: cost.lines
                      .map(
                        (line) => _MaterialLine(
                          line: line,
                          batchYield: cost.effectiveYield,
                          total: cost.batchMaterialCost,
                        ),
                      )
                      .toList(),
                ),
              ),
            ),

            const SectionHeader(title: '수익성 분석', icon: Icons.trending_up),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    LabeledValue(
                      label: '1개 판매 시',
                      value:
                          '매출 ${formatWon(product.sellingPrice)} - '
                          '원가 ${formatWon(cost.unitCost)} = '
                          '이익 ${formatWon(cost.unitMargin)}',
                      bold: true,
                      valueColor: cost.unitMargin >= 0
                          ? AppColors.sage
                          : AppColors.berry,
                    ),
                    const SizedBox(height: 6),
                    LabeledValue(
                      label: '100개 판매 시',
                      value: '이익 ${formatWon(cost.unitMargin * 100)}',
                    ),
                    const SizedBox(height: 6),
                    LabeledValue(
                      label: '손익분기',
                      value: cost.unitMargin > 0
                          ? '원가 회수 ${formatQty(_breakEven(cost))}개'
                          : '마진이 0 이하입니다',
                      valueColor: cost.unitMargin > 0
                          ? AppColors.cocoa
                          : AppColors.berry,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  double _breakEven(ProductCost cost) {
    if (cost.unitMargin <= 0) return 0;
    return cost.batchCost / cost.unitMargin;
  }
}

class _HeroCell extends StatelessWidget {
  const _HeroCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFD9C6B4),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _CostBreakdownRow extends StatelessWidget {
  const _CostBreakdownRow({
    required this.label,
    required this.batchValue,
    required this.unitValue,
    required this.color,
    required this.totalUnit,
  });

  final String label;
  final double batchValue;
  final double unitValue;
  final Color color;
  final double totalUnit;

  @override
  Widget build(BuildContext context) {
    final ratio = totalUnit > 0 ? unitValue / totalUnit : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              formatWon(unitValue),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 42,
              child: Text(
                formatPercent(ratio * 100, digits: 0),
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.steam,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: AppColors.line,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _MaterialLine extends StatelessWidget {
  const _MaterialLine({
    required this.line,
    required this.batchYield,
    required this.total,
  });

  final CostLine line;
  final double batchYield;
  final double total;

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? line.amount / total : 0.0;
    final unitQty = batchYield > 0 ? line.quantity / batchYield : 0.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      line.ingredientName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (line.isMissing || line.status == 'no_cost') ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 12,
                        color: AppColors.berry,
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                formatWon(line.amount),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 7),
              SizedBox(
                width: 40,
                child: Text(
                  formatPercent(ratio * 100, digits: 0),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.steam,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '1배치 ${formatQty(line.quantity)}${line.unitLabel}'
            ' · 개당 ${formatQty(unitQty)}${line.unitLabel}'
            ' · ${formatQty(line.unitCost)}원/${line.unitLabel}',
            style: const TextStyle(
              fontSize: 10.5,
              color: AppColors.steam,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: AppColors.line,
              valueColor: const AlwaysStoppedAnimation(AppColors.crust),
            ),
          ),
        ],
      ),
    );
  }
}
