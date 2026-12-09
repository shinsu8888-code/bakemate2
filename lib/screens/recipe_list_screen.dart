import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'recipe_edit_screen.dart';

/// 레시피 목록 (제품별 레시피 상태)
class RecipeListScreen extends StatelessWidget {
  const RecipeListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final products = state.activeProducts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('레시피'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${products.where((p) => state.recipeForProduct(p.id) != null).length}/${products.length} 등록',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.steam,
                ),
              ),
            ),
          ),
        ],
      ),
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.menu_book_outlined,
              title: '판매 제품이 없습니다',
              message: '먼저 제품을 등록한 후 레시피를 입력하세요.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
                  child: Row(
                    children: [
                      const Icon(
                        Icons.tips_and_updates_outlined,
                        size: 17,
                        color: Color(0xFFC9922E),
                      ),
                      const SizedBox(width: 9),
                      const Expanded(
                        child: Text(
                          '레시피 = 1배치 기준 재료 사용량 + 수율(생산 개수) + 손실률.\n'
                          '재료 단가와 조합해 개당 원가가 자동 계산됩니다.',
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
                const SizedBox(height: 14),
                ...products.map((product) {
                  final recipe = state.recipeForProduct(product.id);
                  final cost = state.calculator.calculate(product);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: _RecipeCard(
                      productName: product.name,
                      sellingPrice: product.sellingPrice,
                      recipeName: recipe?.name ?? '',
                      itemCount: recipe?.items.length ?? 0,
                      batchYield: recipe?.batchYield ?? 0,
                      lossRate: recipe?.lossRate ?? 0,
                      unitCost: cost.unitCost,
                      marginRate: cost.marginRate,
                      hasRecipe: recipe != null,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RecipeEditScreen(productId: product.id),
                          ),
                        );
                        if (context.mounted) {
                          context.read<AppState>().refresh();
                        }
                      },
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({
    required this.productName,
    required this.sellingPrice,
    required this.recipeName,
    required this.itemCount,
    required this.batchYield,
    required this.lossRate,
    required this.unitCost,
    required this.marginRate,
    required this.hasRecipe,
    required this.onTap,
  });

  final String productName;
  final int sellingPrice;
  final String recipeName;
  final int itemCount;
  final double batchYield;
  final double lossRate;
  final double unitCost;
  final double marginRate;
  final bool hasRecipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: hasRecipe
                          ? AppColors.dough
                          : AppColors.line.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: hasRecipe ? AppColors.crust : AppColors.steam,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          productName,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasRecipe
                              ? '재료 $itemCount종 · 1배치 ${formatQty(batchYield)}개'
                                    '${lossRate > 0 ? ' · 손실 ${formatQty(lossRate)}%' : ''}'
                              : '레시피를 등록해주세요',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: hasRecipe
                                ? AppColors.steam
                                : AppColors.berry,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasRecipe)
                    MarginBadge(rate: marginRate)
                  else
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: AppColors.steam,
                    ),
                ],
              ),
              if (hasRecipe) ...[
                const SizedBox(height: 11),
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _SmallStat(label: '판매가', value: formatWon(sellingPrice)),
                    _SmallStat(label: '원가', value: formatWon(unitCost)),
                    _SmallStat(
                      label: '마진',
                      value: formatWon(sellingPrice - unitCost),
                      color: (sellingPrice - unitCost) >= 0
                          ? AppColors.sage
                          : AppColors.berry,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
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
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: color ?? AppColors.cocoa,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
