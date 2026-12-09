import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/product.dart';
import '../models/product_cost.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'cost_detail_screen.dart';

/// 코스트 분석: 제품별 원가·마진 한눈에 보기
class CostScreen extends StatefulWidget {
  const CostScreen({super.key});

  @override
  State<CostScreen> createState() => _CostScreenState();
}

class _CostScreenState extends State<CostScreen> {
  int _sortMode = 0; // 0: 마진율, 1: 마진액, 2: 원가

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final products = state.activeProducts;
    final costs = products.map((p) => state.calculator.calculate(p)).toList();

    final totalRevenuePotential = costs.fold<double>(
      0,
      (a, c) => a + c.sellingPrice.toDouble(),
    );
    final avgCost = costs.isEmpty
        ? 0.0
        : costs.fold<double>(0, (a, c) => a + c.unitCost) / costs.length;
    final avgMarginRate = costs.isEmpty
        ? 0.0
        : costs
                  .where((c) => c.hasRecipe)
                  .fold<double>(0, (a, c) => a + c.marginRate) /
              (costs.where((c) => c.hasRecipe).isEmpty
                  ? 1
                  : costs.where((c) => c.hasRecipe).length);

    final sorted = List<ProductCost>.from(costs);
    switch (_sortMode) {
      case 1:
        sorted.sort((a, b) => b.unitMargin.compareTo(a.unitMargin));
        break;
      case 2:
        sorted.sort((a, b) => b.unitCost.compareTo(a.unitCost));
        break;
      default:
        sorted.sort((a, b) => b.marginRate.compareTo(a.marginRate));
    }

    final warningCount = costs
        .where((c) => !c.hasRecipe || c.hasIncompleteCost)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('코스트 분석'),
        actions: [
          IconButton(
            tooltip: '재료 소요량',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RequirementScreen()),
            ),
            icon: const Icon(Icons.calculate_outlined, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.calculate_outlined,
              title: '분석할 제품이 없습니다',
              message: '제품과 레시피를 등록하면 원가가 자동 계산됩니다.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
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
                      const Text(
                        '평균 마진율',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD9C6B4),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatPercent(avgMarginRate),
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: -1.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '평균 원가 ${formatWon(avgCost)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _HeaderCell(
                              label: '분석 제품',
                              value: '${products.length}개',
                            ),
                          ),
                          Expanded(
                            child: _HeaderCell(
                              label: '판매가 합계',
                              value: formatWon(totalRevenuePotential),
                            ),
                          ),
                          Expanded(
                            child: _HeaderCell(
                              label: '주의 필요',
                              value: '$warningCount개',
                              alert: warningCount > 0,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    _SortChip(
                      label: '마진율순',
                      selected: _sortMode == 0,
                      onTap: () => setState(() => _sortMode = 0),
                    ),
                    const SizedBox(width: 7),
                    _SortChip(
                      label: '마진액순',
                      selected: _sortMode == 1,
                      onTap: () => setState(() => _sortMode = 1),
                    ),
                    const SizedBox(width: 7),
                    _SortChip(
                      label: '원가순',
                      selected: _sortMode == 2,
                      onTap: () => setState(() => _sortMode = 2),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                ...sorted.map((cost) {
                  final product = products.firstWhere(
                    (p) => p.id == cost.productId,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _CostCard(
                      cost: cost,
                      product: product,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              CostDetailScreen(productId: product.id),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.value,
    this.alert = false,
  });

  final String label;
  final String value;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.white.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: alert ? AppColors.butter : Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.crust : AppColors.flour,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.crust : AppColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.steam,
          ),
        ),
      ),
    );
  }
}

class _CostCard extends StatelessWidget {
  const _CostCard({
    required this.cost,
    required this.product,
    required this.onTap,
  });

  final ProductCost cost;
  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasCost = cost.hasRecipe && cost.unitCost > 0;
    final margin = product.sellingPrice - cost.unitCost;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          hasCost
                              ? '판매가 ${formatWon(product.sellingPrice)}'
                              : '레시피/단가 정보 부족',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: hasCost ? AppColors.steam : AppColors.berry,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasCost)
                    MarginBadge(rate: cost.marginRate)
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.berry.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '미완성',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.berry,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 11),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MetricColumn(
                      label: '원가',
                      value: formatWon(cost.unitCost),
                      sub: '재료 ${formatWon(cost.unitMaterialCost)}',
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      label: '마진',
                      value: formatWon(margin),
                      sub: margin >= 0 ? '흑자' : '적자',
                      color: margin >= 0 ? AppColors.sage : AppColors.berry,
                    ),
                  ),
                  Expanded(
                    child: _MetricColumn(
                      label: '원가율',
                      value: formatPercent(cost.costRate),
                      sub: cost.hasIncompleteCost ? '단가 미등록' : '완전',
                      color: cost.hasIncompleteCost
                          ? const Color(0xFFC9922E)
                          : null,
                    ),
                  ),
                ],
              ),
              if (hasCost) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: (cost.costRate * 10).clamp(1, 1000).round(),
                        child: Container(height: 5, color: AppColors.berry),
                      ),
                      Expanded(
                        flex: ((100 - cost.costRate) * 10)
                            .clamp(1, 1000)
                            .round(),
                        child: Container(
                          height: 5,
                          color: AppColors.sage.withValues(alpha: 0.35),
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
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.sub,
    this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.steam,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color ?? AppColors.cocoa,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          sub,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 9.5,
            color: AppColors.steam,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// 오늘 생산 계획 기준 재료 소요량 계산 화면
class RequirementScreen extends StatelessWidget {
  const RequirementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final required = state.calculator.requiredIngredientsFor(state.dateKey);
    final items = required.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(title: Text('재료 소요량 (${state.dateKey})')),
      body: items.isEmpty
          ? const EmptyState(
              icon: Icons.calculate_outlined,
              title: '소요량을 계산할 생산 계획이 없습니다',
              message: '대시보드에서 오늘 생산량을 먼저 입력하세요.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.butter.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.butter.withValues(alpha: 0.5),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.tips_and_updates_outlined,
                        size: 17,
                        color: Color(0xFFC9922E),
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          '오늘 생산 계획(레시피 수율 기준)으로 필요한 재료량입니다.\n'
                          '부족한 재료는 미리 입고하세요.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.55,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF8A6420),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...items.map((e) {
                  final ing = state.ingredients
                      .where((i) => i.id == e.key)
                      .firstOrNull;
                  if (ing == null) return const SizedBox.shrink();
                  final shortage = ing.currentStock - e.value;
                  final isShort = shortage < 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isShort
                                    ? AppColors.berry.withValues(alpha: 0.08)
                                    : AppColors.dough,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isShort
                                    ? Icons.warning_amber_rounded
                                    : Icons.grain,
                                size: 17,
                                color: isShort
                                    ? AppColors.berry
                                    : AppColors.crust,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ing.name,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '필요 ${formatQty(e.value)}${ing.baseUnit} · '
                                    '재고 ${formatQty(ing.currentStock)}${ing.baseUnit}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.steam,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  isShort
                                      ? '-${formatQty(shortage.abs())}${ing.baseUnit}'
                                      : '충분',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                    color: isShort
                                        ? AppColors.berry
                                        : AppColors.sage,
                                  ),
                                ),
                                Text(
                                  formatWon(e.value * ing.avgUnitCost),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.steam,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
