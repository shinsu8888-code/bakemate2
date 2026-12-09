import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 마감 입력 (잔량 → 판매량 자동 계산)
class ClosingScreen extends StatefulWidget {
  const ClosingScreen({super.key});

  @override
  State<ClosingScreen> createState() => _ClosingScreenState();
}

class _ClosingScreenState extends State<ClosingScreen> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    for (final p in state.activeProducts) {
      final value = state.todayRecord.remain[p.id] ?? 0;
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

  int get _totalRemain {
    int total = 0;
    for (final c in _controllers.values) {
      total += int.tryParse(c.text) ?? 0;
    }
    return total;
  }

  int get _totalSales {
    final state = context.read<AppState>();
    int total = 0;
    for (final p in state.activeProducts) {
      final production = state.todayRecord.production[p.id] ?? 0;
      final remain = int.tryParse(_controllers[p.id]?.text ?? '') ?? 0;
      total += production - remain;
    }
    return total;
  }

  double get _expectedRevenue {
    final state = context.read<AppState>();
    double total = 0;
    for (final p in state.activeProducts) {
      final production = state.todayRecord.production[p.id] ?? 0;
      final remain = int.tryParse(_controllers[p.id]?.text ?? '') ?? 0;
      total += (production - remain) * p.sellingPrice;
    }
    return total;
  }

  bool _validate() {
    final state = context.read<AppState>();
    for (final p in state.activeProducts) {
      final production = state.todayRecord.production[p.id] ?? 0;
      final remain = int.tryParse(_controllers[p.id]?.text ?? '') ?? 0;
      if (remain < 0) {
        showSnack(context, '${p.name}의 잔량은 음수가 될 수 없습니다.', error: true);
        return false;
      }
      if (remain > production) {
        showSnack(
          context,
          '${p.name}의 잔량은 생산량($production)보다 많을 수 없습니다.',
          error: true,
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _saveRemain() async {
    if (!_validate()) return;
    final state = context.read<AppState>();
    final record = state.todayRecord;
    for (final entry in _controllers.entries) {
      record.remain[entry.key] = int.tryParse(entry.value.text) ?? 0;
    }
    await state.saveRecord(record);
    if (!mounted) return;
    showSnack(context, '잔량이 저장되었습니다.');
  }

  Future<void> _confirmClosing() async {
    if (!_validate()) return;
    final state = context.read<AppState>();

    final ok = await confirmDialog(
      context,
      title: '마감 확정',
      message:
          '${state.dateKey} 데이터를 확정합니다.\n\n'
          '· 판매량과 매출이 기록됩니다\n'
          '· 생산 원가가 스냅샷 저장됩니다\n'
          '· 날짜가 자동으로 잠깁니다\n\n'
          '수정이 필요하면 잠금을 해제한 후 다시 확정하세요.',
      confirmText: '마감 확정',
    );
    if (!ok) return;

    final record = state.todayRecord;
    for (final entry in _controllers.entries) {
      record.remain[entry.key] = int.tryParse(entry.value.text) ?? 0;
    }
    record.productionCost = state.costOf(record);
    await state.saveRecord(record);
    await state.setLocked(state.dateKey, true);

    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, '마감이 확정되고 잠금 처리되었습니다.');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final products = state.activeProducts;
    final record = state.todayRecord;

    return Scaffold(
      appBar: AppBar(title: Text('마감 입력 · ${state.dateKey}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _TopStat(
                    label: '총 잔량',
                    value: '$_totalRemain',
                    unit: '개',
                    accent: AppColors.sage,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TopStat(
                    label: '판매',
                    value: '$_totalSales',
                    unit: '개',
                    accent: AppColors.crust,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TopStat(
                    label: '매출',
                    value: formatInt(_expectedRevenue),
                    unit: '원',
                    accent: AppColors.butter,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 12,
                  color: AppColors.steam,
                ),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    '생산량이 0인 제품은 목록에서 자동으로 숨겨집니다.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.steam,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: products.isEmpty
                ? const EmptyState(
                    icon: Icons.task_alt_rounded,
                    title: '마감할 제품이 없습니다',
                  )
                : Builder(
                    builder: (context) {
                      final visible = products
                          .where((p) => (record.production[p.id] ?? 0) > 0)
                          .toList();
                      if (visible.isEmpty) {
                        return const EmptyState(
                          icon: Icons.factory_outlined,
                          title: '생산량이 입력된 제품이 없습니다',
                          message: '먼저 생산 입력을 완료하세요.',
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final p = visible[index];
                          final production = record.production[p.id] ?? 0;
                          final remain =
                              int.tryParse(_controllers[p.id]?.text ?? '') ?? 0;
                          final sales = production - remain;
                          final revenue = sales * p.sellingPrice;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(13),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.bakery_dining,
                                          size: 15,
                                          color: AppColors.crust,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const Spacer(),
                                        if (sales > 0)
                                          Text(
                                            formatWon(revenue),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.crust,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 11),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.dough,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              const Text(
                                                '생산',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.steam,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                '$production',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            controller: _controllers[p.id],
                                            keyboardType: TextInputType.number,
                                            textAlign: TextAlign.center,
                                            decoration: const InputDecoration(
                                              hintText: '0',
                                              labelText: '잔량',
                                              contentPadding:
                                                  EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 12,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            color: sales > 0
                                                ? AppColors.butter.withValues(
                                                    alpha: 0.22,
                                                  )
                                                : AppColors.dough,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              const Text(
                                                '판매',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.steam,
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                '$sales',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w900,
                                                  color: sales > 0
                                                      ? AppColors.crust
                                                      : AppColors.steam,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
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
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saveRemain,
                      icon: const Icon(Icons.save_outlined, size: 17),
                      label: const Text('잔량만 저장'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _confirmClosing,
                      icon: const Icon(Icons.task_alt_rounded, size: 17),
                      label: const Text('마감 확정'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopStat extends StatelessWidget {
  const _TopStat({
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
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
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: AppColors.cocoa,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.steam,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
