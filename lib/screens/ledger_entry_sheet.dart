import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/ingredient.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 입고 원장 등록 화면
class LedgerEntrySheet extends StatefulWidget {
  const LedgerEntrySheet({super.key, this.ingredientId});

  final String? ingredientId;

  @override
  State<LedgerEntrySheet> createState() => _LedgerEntrySheetState();
}

class _LedgerEntrySheetState extends State<LedgerEntrySheet> {
  String? _ingredientId;
  LedgerType _type = LedgerType.inbound;
  DateTime _date = DateTime.now();
  late TextEditingController _quantity;
  late TextEditingController _unitCost;
  late TextEditingController _totalPrice;
  late TextEditingController _memo;
  late TextEditingController _supplier;
  bool _priceByTotal = false;

  @override
  void initState() {
    super.initState();
    _ingredientId = widget.ingredientId;
    _quantity = TextEditingController();
    _unitCost = TextEditingController();
    _totalPrice = TextEditingController();
    _memo = TextEditingController();
    _supplier = TextEditingController();
  }

  @override
  void dispose() {
    _quantity.dispose();
    _unitCost.dispose();
    _totalPrice.dispose();
    _memo.dispose();
    _supplier.dispose();
    super.dispose();
  }

  Ingredient? get _ingredient {
    if (_ingredientId == null) return null;
    return context
        .read<AppState>()
        .ingredients
        .where((e) => e.id == _ingredientId)
        .firstOrNull;
  }

  double get _conversionFactor => _ingredient?.conversionFactor ?? 1;

  String get _purchaseUnitLabel {
    final i = _ingredient;
    if (i == null) return '';
    if (i.purchaseUnit.isEmpty) return i.baseUnit;
    return i.purchaseUnit;
  }

  double get _quantityInBase {
    final q = toDouble(_quantity.text);
    if (_type == LedgerType.adjust) return q; // 조정은 기준단위 직접입력
    return q * _conversionFactor;
  }

  double get _unitCostResolved {
    if (_type == LedgerType.adjust) return toDouble(_unitCost.text);
    if (_priceByTotal) {
      final total = toDouble(_totalPrice.text);
      final qty = _quantityInBase;
      if (qty <= 0) return 0;
      return total / qty;
    }
    return toDouble(_unitCost.text) / _conversionFactor;
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final ingredient = _ingredient;
    if (ingredient == null) {
      showSnack(context, '재료를 선택해주세요.', error: true);
      return;
    }

    final qty = _quantityInBase;
    if (qty <= 0) {
      showSnack(context, '수량을 입력해주세요.', error: true);
      return;
    }

    final unitCost = _unitCostResolved;
    if (_type == LedgerType.inbound && unitCost <= 0) {
      showSnack(context, '단가를 입력해주세요.', error: true);
      return;
    }

    if (_type == LedgerType.outbound &&
        qty > ingredient.currentStock + 0.0001) {
      final proceed = await confirmDialog(
        context,
        title: '재고 초과 출고',
        message:
            '현재고(${formatQty(ingredient.currentStock)}${ingredient.baseUnit})보다 '
            '많은 수량을 출고하려고 합니다.\n\n재고는 0으로 처리됩니다. 계속하시겠습니까?',
        confirmText: '계속',
      );
      if (!proceed) return;
    }

    await state.addLedgerEntry(
      PurchaseEntry(
        id: newId('pe_'),
        ingredientId: ingredient.id,
        date: _date,
        type: _type,
        quantity: qty,
        unitCost: unitCost,
        supplier: _supplier.text.trim().isEmpty
            ? ingredient.supplier
            : _supplier.text.trim(),
        memo: _memo.text.trim(),
        inputQuantity: _type == LedgerType.adjust
            ? qty
            : toDouble(_quantity.text),
        inputUnit: _type == LedgerType.adjust
            ? ingredient.baseUnit
            : _purchaseUnitLabel,
      ),
    );

    if (!mounted) return;
    Navigator.pop(context, true);
    showSnack(context, '${_type.label}이(가) 등록되었습니다.');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ingredients = state.activeIngredients;
    final ingredient = _ingredient;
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
            const Text(
              '입고 원장 등록',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '입고 단가로 이동평균 단가가 자동 갱신됩니다.',
              style: TextStyle(fontSize: 12, color: AppColors.steam),
            ),
            const SizedBox(height: 16),

            // 거래 유형
            Row(
              children: LedgerType.values.map((t) {
                final selected = _type == t;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() => _type = t),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? AppColors.crust : AppColors.dough,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: selected ? AppColors.crust : AppColors.line,
                          ),
                        ),
                        child: Text(
                          t.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.steam,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue:
                  _ingredientId != null &&
                      ingredients.any((e) => e.id == _ingredientId)
                  ? _ingredientId
                  : null,
              decoration: const InputDecoration(labelText: '재료 선택 *'),
              isExpanded: true,
              items: ingredients
                  .map(
                    (i) => DropdownMenuItem(
                      value: i.id,
                      child: Text(
                        '${i.name}  (${i.baseUnit})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() {
                _ingredientId = v;
                _quantity.clear();
                _unitCost.clear();
                _totalPrice.clear();
              }),
            ),

            if (ingredient != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.dough,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: LabeledValue(
                        label: '현재고',
                        value:
                            '${formatQty(ingredient.currentStock)}${ingredient.baseUnit}',
                        dense: true,
                      ),
                    ),
                    Expanded(
                      child: LabeledValue(
                        label: '현재단가',
                        value:
                            '${formatQty(ingredient.avgUnitCost)}원/${ingredient.baseUnit}',
                        dense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            // 날짜
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _date = picked);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.flour,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: AppColors.steam,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      dateKey(_date),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.expand_more, size: 18),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: NumberField(
                    controller: _quantity,
                    label: _type == LedgerType.adjust
                        ? '실사 수량 (${ingredient?.baseUnit ?? ''})'
                        : '수량 (${_purchaseUnitLabel.isEmpty ? '단위' : _purchaseUnitLabel})',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),

            if (_type != LedgerType.adjust) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    _priceByTotal ? '총 금액 입력' : '단가 입력',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.steam,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Switch.adaptive(
                    value: _priceByTotal,
                    activeTrackColor: AppColors.crust,
                    onChanged: (v) => setState(() => _priceByTotal = v),
                  ),
                ],
              ),
              if (_priceByTotal)
                NumberField(
                  controller: _totalPrice,
                  label: '총 구매금액',
                  suffix: '원',
                  onChanged: (_) => setState(() {}),
                )
              else
                NumberField(
                  controller: _unitCost,
                  label:
                      '단가 (1${_purchaseUnitLabel.isEmpty ? '단위' : _purchaseUnitLabel} 당)',
                  suffix: '원',
                  onChanged: (_) => setState(() {}),
                ),
            ] else
              NumberField(
                controller: _unitCost,
                label: '단가 (${ingredient?.baseUnit ?? ''}당, 선택)',
                suffix: '원',
                onChanged: (_) => setState(() {}),
              ),

            if (ingredient != null && _quantityInBase > 0) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.butter.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.butter.withValues(alpha: 0.55),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          '기준단위 환산',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF8A6420),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${formatQty(_quantityInBase)}${ingredient.baseUnit}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF8A6420),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (_type == LedgerType.inbound)
                      Text(
                        '적용 단가: ${formatQty(_unitCostResolved)}원/${ingredient.baseUnit}'
                        ' · 총 ${formatWon(_unitCostResolved * _quantityInBase)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF8A6420),
                        ),
                      ),
                    if (_type == LedgerType.inbound)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          '예상 이동평균: ${formatQty(_expectedAvg(ingredient))}원/${ingredient.baseUnit}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF8A6420),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),
            TextField(
              controller: _supplier,
              decoration: InputDecoration(
                labelText: '거래처',
                hintText: ingredient?.supplier ?? '거래처명',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _memo,
              decoration: const InputDecoration(
                labelText: '메모',
                hintText: '예) 25kg 1포대 / 세금계산서 발행',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check, size: 18),
                label: Text('${_type.label} 등록'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _expectedAvg(Ingredient i) {
    final qty = _quantityInBase;
    final cost = _unitCostResolved;
    if (qty <= 0 || cost <= 0) return i.avgUnitCost;
    final newStock = i.currentStock + qty;
    if (newStock <= 0) return i.avgUnitCost;
    return ((i.currentStock * i.avgUnitCost) + (qty * cost)) / newStock;
  }
}
