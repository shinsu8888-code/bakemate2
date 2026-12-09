import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 레시피 입력/수정
class RecipeEditScreen extends StatefulWidget {
  const RecipeEditScreen({super.key, required this.productId});

  final String productId;

  @override
  State<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _RecipeEditScreenState extends State<RecipeEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _batchYield;
  late final TextEditingController _lossRate;
  late final TextEditingController _laborCost;
  late final TextEditingController _overheadCost;
  late final TextEditingController _memo;
  late List<_ItemRow> _rows;

  Recipe? _existing;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final product = state.products.firstWhere((p) => p.id == widget.productId);
    _existing = state.recipeForProduct(widget.productId);

    _name = TextEditingController(
      text: _existing?.name.isNotEmpty == true
          ? _existing!.name
          : '${product.name} 레시피',
    );
    _batchYield = TextEditingController(
      text: _existing == null ? '' : formatQty(_existing!.batchYield),
    );
    _lossRate = TextEditingController(
      text: _existing == null ? '' : formatQty(_existing!.lossRate),
    );
    _laborCost = TextEditingController(
      text: _existing == null ? '' : formatQty(_existing!.laborCost),
    );
    _overheadCost = TextEditingController(
      text: _existing == null ? '' : formatQty(_existing!.overheadCost),
    );
    _memo = TextEditingController(text: _existing?.memo ?? '');

    _rows = (_existing?.items ?? [])
        .map(
          (e) => _ItemRow(ingredientId: e.ingredientId, quantity: e.quantity),
        )
        .toList();
    if (_rows.isEmpty) _rows.add(_ItemRow());
  }

  @override
  void dispose() {
    _name.dispose();
    _batchYield.dispose();
    _lossRate.dispose();
    _laborCost.dispose();
    _overheadCost.dispose();
    _memo.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  double get _effectiveYield {
    final y = toDouble(_batchYield.text);
    final loss = toDouble(_lossRate.text).clamp(0, 99.9) / 100;
    return y * (1 - loss);
  }

  double get _materialCost {
    double total = 0;
    final state = context.read<AppState>();
    for (final row in _rows) {
      if (row.ingredientId == null) continue;
      final ing = state.ingredients
          .where((e) => e.id == row.ingredientId)
          .firstOrNull;
      if (ing == null) continue;
      total += toDouble(row.quantity.text) * ing.avgUnitCost;
    }
    return total;
  }

  double get _unitCost {
    final y = _effectiveYield;
    if (y <= 0) return 0;
    return (_materialCost +
            toDouble(_laborCost.text) +
            toDouble(_overheadCost.text)) /
        y;
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final items = <RecipeItem>[];

    for (final row in _rows) {
      if (row.ingredientId == null) continue;
      final qty = toDouble(row.quantity.text);
      if (qty <= 0) continue;
      final ing = state.ingredients
          .where((e) => e.id == row.ingredientId)
          .firstOrNull;
      if (ing == null) continue;
      items.add(
        RecipeItem(
          ingredientId: ing.id,
          quantity: qty,
          ingredientNameSnapshot: ing.name,
          baseUnitSnapshot: ing.baseUnit,
        ),
      );
    }

    if (items.isEmpty) {
      showSnack(context, '재료를 1개 이상 입력해주세요.', error: true);
      return;
    }

    final yieldValue = toDouble(_batchYield.text);
    if (yieldValue <= 0) {
      showSnack(context, '1배치 생산량(수율)을 입력해주세요.', error: true);
      return;
    }

    final duplicateCheck = <String>{};
    for (final i in items) {
      if (!duplicateCheck.add(i.ingredientId)) {
        showSnack(context, '같은 재료가 중복 입력되었습니다.', error: true);
        return;
      }
    }

    final recipe = Recipe(
      id: _existing?.id ?? newId('r_'),
      productId: widget.productId,
      name: _name.text.trim(),
      batchYield: yieldValue,
      lossRate: toDouble(_lossRate.text).clamp(0, 99.9),
      laborCost: toDouble(_laborCost.text),
      overheadCost: toDouble(_overheadCost.text),
      memo: _memo.text.trim(),
      items: items,
    );

    await state.saveRecipe(recipe);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, '레시피가 저장되었습니다.');
  }

  Future<void> _addIngredient() async {
    final state = context.read<AppState>();
    final selected = await showModalBottomSheet<Ingredient>(
      context: context,
      backgroundColor: AppColors.flour,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _IngredientPicker(
        excludeIds: _rows
            .map((e) => e.ingredientId)
            .whereType<String>()
            .toSet(),
      ),
    );
    if (selected == null) return;
    setState(() {
      final emptyRow = _rows.where((r) => r.ingredientId == null).firstOrNull;
      if (emptyRow != null) {
        emptyRow.ingredientId = selected.id;
      } else {
        _rows.add(_ItemRow(ingredientId: selected.id));
      }
    });
    state.refresh();
  }

  void _removeRow(int index) {
    setState(() {
      final row = _rows.removeAt(index);
      row.dispose();
      if (_rows.isEmpty) _rows.add(_ItemRow());
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final product = state.products.firstWhere((p) => p.id == widget.productId);
    final recipeCost = _unitCost;
    final margin = product.sellingPrice - recipeCost;
    final marginRate = product.sellingPrice > 0
        ? (margin / product.sellingPrice) * 100
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.name),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: '레시피 삭제',
              onPressed: () async {
                final navigator = Navigator.of(context);
                final recipeId = _existing!.id;
                final ok = await confirmDialog(
                  context,
                  title: '레시피 삭제',
                  message: '"${product.name}" 레시피를 삭제하시겠습니까?',
                  confirmText: '삭제',
                  destructive: true,
                );
                if (!ok) return;
                await state.deleteRecipe(recipeId);
                navigator.pop();
              },
              icon: const Icon(
                Icons.delete_outline,
                size: 20,
                color: AppColors.berry,
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        children: [
          // 실시간 원가 미리보기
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
                Row(
                  children: [
                    const Text(
                      '개당 원가 (예상)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD9C6B4),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '판매가 ${formatWon(product.sellingPrice)}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(
                    formatWon(recipeCost),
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
                      child: _PreviewCell(
                        label: '재료비(배치)',
                        value: formatWon(_materialCost),
                      ),
                    ),
                    Expanded(
                      child: _PreviewCell(
                        label: '마진',
                        value: formatWon(margin),
                      ),
                    ),
                    Expanded(
                      child: _PreviewCell(
                        label: '마진율',
                        value: formatPercent(marginRate),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SectionHeader(title: '레시피 정보', icon: Icons.info_outline),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: '레시피명'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NumberField(
                          controller: _batchYield,
                          label: '1배치 생산량 *',
                          suffix: product.unitLabel,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: NumberField(
                          controller: _lossRate,
                          label: '손실률',
                          suffix: '%',
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NumberField(
                          controller: _laborCost,
                          label: '인건비(배치)',
                          suffix: '원',
                          allowDecimal: false,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: NumberField(
                          controller: _overheadCost,
                          label: '경비(배치)',
                          suffix: '원',
                          allowDecimal: false,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 12,
                        color: AppColors.steam,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '손실률 반영 실 생산량: ${formatQty(_effectiveYield)}${product.unitLabel}'
                          ' · 인건비/경비는 배치 기준으로 개당 환산됩니다.',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.steam,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SectionHeader(
            title: '재료 사용량',
            icon: Icons.egg_alt_outlined,
            trailing: TextButton.icon(
              onPressed: _addIngredient,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('재료 추가', style: TextStyle(fontSize: 12.5)),
            ),
          ),

          ..._buildItemRows(),

          SectionHeader(title: '메모', icon: Icons.notes_outlined),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: TextField(
                controller: _memo,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: '예) 반죽 30분 휴지 후 성형, 오븐 200도 12분',
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        decoration: const BoxDecoration(
          color: AppColors.flour,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('레시피 저장'),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildItemRows() {
    final state = context.watch<AppState>();
    final rows = <Widget>[];

    for (var i = 0; i < _rows.length; i++) {
      final row = _rows[i];
      final ing = row.ingredientId == null
          ? null
          : state.ingredients
                .where((e) => e.id == row.ingredientId)
                .firstOrNull;

      final qty = toDouble(row.quantity.text);
      final amount = ing == null ? 0.0 : qty * ing.avgUnitCost;

      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final selected =
                                await showModalBottomSheet<Ingredient>(
                                  context: context,
                                  backgroundColor: AppColors.flour,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(22),
                                    ),
                                  ),
                                  builder: (_) => _IngredientPicker(
                                    excludeIds: _rows
                                        .where((r) => r.ingredientId != null)
                                        .map((r) => r.ingredientId!)
                                        .where((id) => id != row.ingredientId)
                                        .toSet(),
                                  ),
                                );
                            if (selected == null) return;
                            setState(() => row.ingredientId = selected.id);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: ing == null
                                  ? AppColors.berry.withValues(alpha: 0.06)
                                  : AppColors.dough,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ing == null
                                    ? AppColors.berry.withValues(alpha: 0.35)
                                    : AppColors.line,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ing?.name ?? '재료 선택',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: ing == null
                                          ? AppColors.berry
                                          : AppColors.cocoa,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.expand_more, size: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 108,
                        child: TextField(
                          controller: row.quantity,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textAlign: TextAlign.right,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: '0',
                            suffixText: ing?.baseUnit ?? '',
                            suffixStyle: const TextStyle(
                              fontSize: 12,
                              color: AppColors.steam,
                              fontWeight: FontWeight.w700,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _removeRow(i),
                        icon: const Icon(
                          Icons.close,
                          size: 17,
                          color: AppColors.steam,
                        ),
                      ),
                    ],
                  ),
                  if (ing != null) ...[
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Text(
                          '단가 ${formatQty(ing.avgUnitCost)}원/${ing.baseUnit}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: ing.avgUnitCost > 0
                                ? AppColors.steam
                                : AppColors.berry,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          formatWon(amount),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.cocoa,
                          ),
                        ),
                      ],
                    ),
                    if (ing.avgUnitCost <= 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 12,
                              color: AppColors.berry,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '이 재료의 단가가 없어 원가에 반영되지 않습니다.',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.berry.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w600,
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
        ),
      );
    }

    return rows;
  }
}

class _ItemRow {
  _ItemRow({this.ingredientId, double? quantity})
    : quantity = TextEditingController(
        text: quantity == null ? '' : formatQty(quantity),
      );

  String? ingredientId;
  final TextEditingController quantity;

  void dispose() => quantity.dispose();
}

class _PreviewCell extends StatelessWidget {
  const _PreviewCell({required this.label, required this.value});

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
            fontSize: 10,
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
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

/// 재료 선택 바텀시트
class _IngredientPicker extends StatefulWidget {
  const _IngredientPicker({required this.excludeIds});

  final Set<String> excludeIds;

  @override
  State<_IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends State<_IngredientPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final list = state.ingredients
        .where(
          (i) =>
              !widget.excludeIds.contains(i.id) &&
              (_query.isEmpty ||
                  i.name.toLowerCase().contains(_query.toLowerCase())),
        )
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scrollController) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Row(
              children: [
                const Text(
                  '재료 선택',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const Spacer(),
                Text(
                  '${list.length}종',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.steam,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: '재료 검색',
                prefixIcon: Icon(Icons.search, size: 19),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(
                    icon: Icons.search_off,
                    title: '선택할 재료가 없습니다',
                    message: '재료 탭에서 먼저 재료를 등록하세요.',
                  )
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final i = list[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 7),
                        child: ListTile(
                          dense: true,
                          title: Text(
                            i.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            '${formatQty(i.currentStock)}${i.baseUnit} · '
                            '${formatQty(i.avgUnitCost)}원/${i.baseUnit}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: const Icon(
                            Icons.add_circle_outline,
                            size: 19,
                            color: AppColors.crust,
                          ),
                          onTap: () => Navigator.pop(context, i),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
