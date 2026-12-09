import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 생산 입력
class ProductionScreen extends StatefulWidget {
  const ProductionScreen({super.key});

  @override
  State<ProductionScreen> createState() => _ProductionScreenState();
}

class _ProductionScreenState extends State<ProductionScreen> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    for (final p in state.activeProducts) {
      final value = state.todayRecord.production[p.id] ?? 0;
      _controllers[p.id] = TextEditingController(
        text: value == 0 ? '' : value.toString(),
      )..addListener(_recalc);
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _recalc() {
    if (mounted) setState(() {});
  }

  int get _total {
    int total = 0;
    for (final c in _controllers.values) {
      total += int.tryParse(c.text) ?? 0;
    }
    return total;
  }

  double get _expectedCost {
    final state = context.read<AppState>();
    double total = 0;
    for (final p in state.activeProducts) {
      final qty = int.tryParse(_controllers[p.id]?.text ?? '') ?? 0;
      if (qty <= 0) continue;
      total += state.calculator.calculate(p).unitCost * qty;
    }
    return total;
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final record = state.todayRecord;

    for (final entry in _controllers.entries) {
      record.production[entry.key] = int.tryParse(entry.value.text) ?? 0;
    }

    // 잔량이 생산량보다 크면 보정
    for (final p in state.activeProducts) {
      final prod = record.production[p.id] ?? 0;
      final remain = record.remain[p.id] ?? 0;
      if (remain > prod) record.remain[p.id] = prod;
    }

    await state.saveRecord(record);
    if (!mounted) return;
    showSnack(context, '생산량이 저장되었습니다.');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final products = state.activeProducts;

    return Scaffold(
      appBar: AppBar(title: Text('생산 입력 · ${state.dateKey}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.butter.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.butter.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '총 생산량',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF8A6420),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_total 개',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF8A6420),
                            letterSpacing: -0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.flour,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '예상 재료원가',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.steam,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          child: Text(
                            formatWon(_expectedCost),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: products.isEmpty
                ? const EmptyState(
                    icon: Icons.factory_outlined,
                    title: '판매 중인 제품이 없습니다',
                    message: '제품 관리에서 제품을 먼저 등록하세요.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final p = products[index];
                      final cost = state.calculator.calculate(p);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: AppColors.dough,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.bakery_dining,
                                    size: 17,
                                    color: AppColors.crust,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '판매가 ${formatWon(p.sellingPrice)} · '
                                        '원가 ${cost.hasRecipe ? formatWon(cost.unitCost) : '-'}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: AppColors.steam,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: TextField(
                                    controller: _controllers[p.id],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.right,
                                    decoration: const InputDecoration(
                                      hintText: '0',
                                      suffixText: '개',
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 11,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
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
            label: const Text('생산량 저장'),
          ),
        ),
      ),
    );
  }
}
