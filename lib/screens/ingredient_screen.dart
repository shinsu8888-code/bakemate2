import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/ingredient.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'ingredient_detail_screen.dart';
import 'ledger_screen.dart';

/// 재료 관리 (재고·단가 요약)
class IngredientScreen extends StatefulWidget {
  const IngredientScreen({super.key});

  @override
  State<IngredientScreen> createState() => _IngredientScreenState();
}

class _IngredientScreenState extends State<IngredientScreen> {
  String _query = '';
  String _category = '전체';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final all = state.ingredients;

    final categories = <String>['전체'];
    for (final i in all) {
      if (!categories.contains(i.category)) categories.add(i.category);
    }

    final filtered = all.where((i) {
      final matchQuery =
          _query.isEmpty || i.name.toLowerCase().contains(_query.toLowerCase());
      final matchCat = _category == '전체' || i.category == _category;
      return matchQuery && matchCat;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('재료 · 재고'),
        actions: [
          IconButton(
            tooltip: '입고 원장',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LedgerScreen()),
            ),
            icon: const Icon(Icons.receipt_long_outlined, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: '재료 검색',
                        prefixIcon: Icon(Icons.search, size: 19),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: () => _showIngredientSheet(context, null),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('재료'),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, i) {
                final cat = categories[i];
                final selected = cat == _category;
                return GestureDetector(
                  onTap: () => setState(() => _category = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.crust : AppColors.flour,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppColors.crust : AppColors.line,
                      ),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : AppColors.steam,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryChip(
                    label: '재료',
                    value: '${all.length}종',
                    icon: Icons.egg_alt_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryChip(
                    label: '재고금액',
                    value: formatWon(state.totalStockValue),
                    icon: Icons.savings_outlined,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SummaryChip(
                    label: '부족',
                    value: '${state.lowStockIngredients.length}종',
                    icon: Icons.warning_amber_rounded,
                    alert: state.lowStockIngredients.isNotEmpty,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: filtered.isEmpty
                ? EmptyState(
                    icon: Icons.egg_alt_outlined,
                    title: _query.isEmpty ? '등록된 재료가 없습니다' : '검색 결과가 없습니다',
                    message: _query.isEmpty
                        ? '재료를 등록하고 입고 원장을 기록하면\n이동평균 단가가 자동 계산됩니다.'
                        : '다른 검색어로 시도해보세요.',
                    action: _query.isEmpty
                        ? FilledButton.icon(
                            onPressed: () =>
                                _showIngredientSheet(context, null),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('재료 등록'),
                          )
                        : null,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      return _IngredientTile(ingredient: filtered[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.icon,
    this.alert = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final color = alert ? AppColors.berry : AppColors.crust;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: alert
            ? AppColors.berry.withValues(alpha: 0.07)
            : AppColors.flour,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: alert
              ? AppColors.berry.withValues(alpha: 0.28)
              : AppColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.steam,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({required this.ingredient});

  final Ingredient ingredient;

  @override
  Widget build(BuildContext context) {
    final low = ingredient.isLowStock;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  IngredientDetailScreen(ingredientId: ingredient.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: low
                            ? AppColors.berry.withValues(alpha: 0.08)
                            : AppColors.dough,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.grain,
                        size: 17,
                        color: low ? AppColors.berry : AppColors.crust,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  ingredient.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (low) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.berry.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    '부족',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.berry,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${ingredient.baseUnit}당 '
                            '${formatQty(ingredient.avgUnitCost)}원',
                            style: const TextStyle(
                              fontSize: 11.5,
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
                          '${formatQty(ingredient.currentStock)}${ingredient.baseUnit}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: low ? AppColors.berry : AppColors.cocoa,
                          ),
                        ),
                        Text(
                          formatWon(ingredient.stockValue),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.steam,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (ingredient.safetyStock <= 0)
                        ? null
                        : (ingredient.currentStock /
                                  (ingredient.safetyStock * 3))
                              .clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: AppColors.line,
                    valueColor: AlwaysStoppedAnimation(
                      low ? AppColors.berry : AppColors.sage,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 재료 등록/수정 바텀시트
Future<void> _showIngredientSheet(
  BuildContext context,
  Ingredient? existing,
) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.flour,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _IngredientFormSheet(ingredient: existing),
  );
}

class _IngredientFormSheet extends StatefulWidget {
  const _IngredientFormSheet({this.ingredient});

  final Ingredient? ingredient;

  @override
  State<_IngredientFormSheet> createState() => _IngredientFormSheetState();
}

class _IngredientFormSheetState extends State<_IngredientFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _baseUnit;
  late final TextEditingController _purchaseUnit;
  late final TextEditingController _factor;
  late final TextEditingController _initialStock;
  late final TextEditingController _initialPrice;
  late final TextEditingController _safety;
  late final TextEditingController _supplier;
  late String _category;

  static const _units = ['g', 'ml', '개'];
  static const _categories = ['가루류', '유지류', '유제품', '조미료', '발효제', '충전류', '기타'];

  @override
  void initState() {
    super.initState();
    final i = widget.ingredient;
    _name = TextEditingController(text: i?.name ?? '');
    _baseUnit = TextEditingController(text: i?.baseUnit ?? 'g');
    _purchaseUnit = TextEditingController(text: i?.purchaseUnit ?? 'kg');
    _factor = TextEditingController(
      text: i == null ? '1000' : formatQty(i.conversionFactor),
    );
    _initialStock = TextEditingController(
      text: i == null ? '' : formatQty(i.currentStock),
    );
    _initialPrice = TextEditingController(
      text: i == null ? '' : formatQty(i.avgUnitCost),
    );
    _safety = TextEditingController(
      text: i == null ? '' : formatQty(i.safetyStock),
    );
    _supplier = TextEditingController(text: i?.supplier ?? '');
    _category = i?.category ?? '기타';
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUnit.dispose();
    _purchaseUnit.dispose();
    _factor.dispose();
    _initialStock.dispose();
    _initialPrice.dispose();
    _safety.dispose();
    _supplier.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final name = _name.text.trim();
    if (name.isEmpty) {
      showSnack(context, '재료명을 입력해주세요.', error: true);
      return;
    }

    final duplicate = state.ingredients.any(
      (i) => i.name == name && i.id != widget.ingredient?.id,
    );
    if (duplicate) {
      showSnack(context, '이미 등록된 재료명입니다.', error: true);
      return;
    }

    final isNew = widget.ingredient == null;

    if (isNew) {
      final ingredient = Ingredient(
        id: newId('i_'),
        name: name,
        baseUnit: _baseUnit.text.trim().isEmpty ? 'g' : _baseUnit.text.trim(),
        purchaseUnit: _purchaseUnit.text.trim(),
        conversionFactor: toDouble(_factor.text, 1).clamp(0.0001, 1000000),
        safetyStock: toDouble(_safety.text),
        supplier: _supplier.text.trim(),
        category: _category,
      );
      await state.saveIngredient(ingredient);

      final stock = toDouble(_initialStock.text);
      final price = toDouble(_initialPrice.text);
      if (stock > 0 && price > 0) {
        await state.addLedgerEntry(
          PurchaseEntry(
            id: newId('pe_'),
            ingredientId: ingredient.id,
            date: DateTime.now(),
            type: LedgerType.inbound,
            quantity: stock,
            unitCost: price,
            supplier: _supplier.text.trim(),
            memo: '최초 등록 재고',
            inputQuantity: stock / ingredient.conversionFactor,
            inputUnit: ingredient.purchaseUnit.isEmpty
                ? ingredient.baseUnit
                : ingredient.purchaseUnit,
          ),
        );
      }
    } else {
      final i = widget.ingredient!;
      await state.saveIngredient(
        i.copyWith(
          name: name,
          baseUnit: _baseUnit.text.trim().isEmpty ? 'g' : _baseUnit.text.trim(),
          purchaseUnit: _purchaseUnit.text.trim(),
          conversionFactor: toDouble(_factor.text, 1).clamp(0.0001, 1000000),
          safetyStock: toDouble(_safety.text),
          supplier: _supplier.text.trim(),
          category: _category,
        ),
      );
    }

    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, isNew ? '재료가 등록되었습니다.' : '재료가 수정되었습니다.');
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.ingredient == null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isNew ? '재료 등록' : '재료 수정',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '단가는 기준 단위(g/ml/개) 1단위당 원 단위로 관리됩니다.',
              style: TextStyle(fontSize: 12, color: AppColors.steam),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: '재료명 *'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _units.contains(_baseUnit.text)
                        ? _baseUnit.text
                        : 'g',
                    decoration: const InputDecoration(labelText: '기준 단위'),
                    items: _units
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) => setState(() => _baseUnit.text = v ?? 'g'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _purchaseUnit,
                    decoration: const InputDecoration(
                      labelText: '구매 단위',
                      hintText: 'kg / L / 봉지',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            NumberField(
              controller: _factor,
              label: '환산 계수',
              hint: '1 구매단위 = ? 기준단위',
              suffix: _baseUnit.text,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 3),
              child: Text(
                '예) 1kg을 g으로 관리하면 계수는 1000',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.steam.withValues(alpha: 0.9),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: '카테고리'),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? '기타'),
            ),
            const SizedBox(height: 12),
            NumberField(
              controller: _safety,
              label: '안전재고',
              suffix: _baseUnit.text,
            ),
            if (isNew) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: NumberField(
                      controller: _initialStock,
                      label: '최초 재고',
                      suffix: _baseUnit.text,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: NumberField(
                      controller: _initialPrice,
                      label: '${_baseUnit.text}당 단가',
                      suffix: '원',
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 5, left: 3),
                child: Text(
                  '최초 재고와 단가를 입력하면 입고 원장에 자동 기록됩니다.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.steam.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _supplier,
              decoration: const InputDecoration(labelText: '거래처'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check, size: 18),
                label: Text(isNew ? '재료 등록' : '저장'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
