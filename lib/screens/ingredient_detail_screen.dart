import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/ingredient.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'ledger_entry_sheet.dart';
import 'ledger_screen.dart';

/// 재료 상세 (재고/단가/원장/이 재료를 쓰는 제품)
class IngredientDetailScreen extends StatelessWidget {
  const IngredientDetailScreen({super.key, required this.ingredientId});

  final String ingredientId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ingredient = state.ingredients
        .where((e) => e.id == ingredientId)
        .firstOrNull;

    if (ingredient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('재료')),
        body: const EmptyState(title: '재료를 찾을 수 없습니다'),
      );
    }

    final history = state.ledgerFor(ingredientId);
    final usedIn = state.recipes
        .where((r) => r.items.any((i) => i.ingredientId == ingredientId))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(ingredient.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        children: [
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        ingredient.category,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (ingredient.isLowStock) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.berry,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '재고부족',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  '현재고',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD9C6B4),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  child: Text(
                    '${formatQty(ingredient.currentStock)}${ingredient.baseUnit}',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _HeroCell(
                        label: '이동평균 단가',
                        value:
                            '${formatQty(ingredient.avgUnitCost)}원/${ingredient.baseUnit}',
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                    Expanded(
                      child: _HeroCell(
                        label: '재고 금액',
                        value: formatWon(ingredient.stockValue),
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
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final result = await showModalBottomSheet<bool>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: AppColors.flour,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(22),
                        ),
                      ),
                      builder: (_) =>
                          LedgerEntrySheet(ingredientId: ingredientId),
                    );
                    if (result == true && context.mounted) {
                      context.read<AppState>().refresh();
                    }
                  },
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('입고 등록'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          IngredientLedgerScreen(ingredientId: ingredientId),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 17),
                  label: const Text('전체 원장'),
                ),
              ),
            ],
          ),

          const SectionHeader(title: '기본 정보', icon: Icons.info_outline),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  LabeledValue(label: '기준 단위', value: ingredient.baseUnit),
                  LabeledValue(
                    label: '구매 단위',
                    value: ingredient.purchaseUnit.isEmpty
                        ? '-'
                        : '${ingredient.purchaseUnit} '
                              '(${formatQty(ingredient.conversionFactor)}${ingredient.baseUnit})',
                  ),
                  LabeledValue(
                    label: '구매단가',
                    value: ingredient.purchaseUnit.isEmpty
                        ? '-'
                        : '${formatWon(ingredient.purchaseUnitCost)} / '
                              '${ingredient.purchaseUnit}',
                  ),
                  LabeledValue(
                    label: '안전재고',
                    value: ingredient.safetyStock > 0
                        ? '${formatQty(ingredient.safetyStock)}${ingredient.baseUnit}'
                        : '미설정',
                  ),
                  LabeledValue(
                    label: '거래처',
                    value: ingredient.supplier.isEmpty
                        ? '-'
                        : ingredient.supplier,
                  ),
                ],
              ),
            ),
          ),

          if (usedIn.isNotEmpty) ...[
            const SectionHeader(
              title: '이 재료를 사용하는 레시피',
              icon: Icons.menu_book_outlined,
            ),
            ...usedIn.map((r) {
              final product = state.products
                  .where((p) => p.id == r.productId)
                  .firstOrNull;
              final item = r.items
                  .where((i) => i.ingredientId == ingredientId)
                  .first;
              final batches = r.effectiveYield > 0
                  ? '개당 ${formatQty(item.quantity / r.effectiveYield)}${ingredient.baseUnit}'
                  : '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    dense: true,
                    title: Text(
                      product?.name ?? r.name,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      '1배치 ${formatQty(item.quantity)}${ingredient.baseUnit}'
                      '${batches.isNotEmpty ? ' · $batches' : ''}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
                ),
              );
            }),
          ],

          const SectionHeader(title: '최근 거래', icon: Icons.history_rounded),
          if (history.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  '거래 내역이 없습니다.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.steam),
                ),
              ),
            )
          else
            ...history.take(5).map((e) {
              final isIn = e.type == LedgerType.inbound;
              final color = isIn ? AppColors.sage : AppColors.berry;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            e.type.label,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          dateKey(e.date),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.steam,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${formatQty(e.quantity)}${ingredient.baseUnit}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          formatWon(e.amount),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.steam,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.berry,
              side: const BorderSide(color: AppColors.line),
            ),
            onPressed: () async {
              final ok = await confirmDialog(
                context,
                title: '재료 삭제',
                message:
                    '"${ingredient.name}" 재료를 삭제하시겠습니까?\n\n'
                    '관련 원장 기록과 레시피 구성에서도 제거됩니다.',
                confirmText: '삭제',
                destructive: true,
              );
              if (!ok) return;
              await state.deleteIngredient(ingredientId);
              if (context.mounted) {
                Navigator.pop(context);
                showSnack(context, '삭제되었습니다.');
              }
            },
            icon: const Icon(Icons.delete_outline, size: 17),
            label: const Text('재료 삭제'),
          ),
        ],
      ),
    );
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
