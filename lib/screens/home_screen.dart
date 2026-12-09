import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/product_cost.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'closing_screen.dart';
import 'cost_screen.dart';
import 'product_screen.dart';
import 'production_screen.dart';

/// 대시보드: 오늘 생산/판매/매출/원가 요약 + 빠른 실행
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showDetail = false;

  Future<void> _pickDate() async {
    final state = context.read<AppState>();
    final picked = await showDatePicker(
      context: context,
      initialDate: state.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: '날짜 선택',
    );
    if (picked != null) state.setDate(picked);
  }

  Future<void> _toggleLock() async {
    final state = context.read<AppState>();
    if (state.isLocked) {
      final ok = await confirmDialog(
        context,
        title: '잠금 해제',
        message:
            '${state.dateKey} 마감을 잠금 해제하시겠습니까?\n\n'
            '잠금 해제 후 생산량과 잔량을 다시 수정할 수 있습니다.',
        confirmText: '잠금 해제',
      );
      if (!ok) return;
      await state.setLocked(state.dateKey, false);
      if (mounted) showSnack(context, '잠금이 해제되었습니다.');
    } else {
      final ok = await confirmDialog(
        context,
        title: '날짜 잠금',
        message:
            '${state.dateKey} 를 잠그시겠습니까?\n\n'
            '잠긴 날짜는 생산/마감 입력이 제한됩니다.',
        confirmText: '잠금',
      );
      if (!ok) return;
      await state.setLocked(state.dateKey, true);
      if (mounted) showSnack(context, '날짜가 잠겼습니다.');
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) context.read<AppState>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final record = state.selectedRecord;
    final revenue = state.revenueOf(record);
    final cost = state.costOf(record);
    final profit = revenue - cost;
    final locked = state.isLocked;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.crust,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const Text('🍞', style: TextStyle(fontSize: 17)),
            ),
            const SizedBox(width: 9),
            const Text('BakeMate'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: locked ? '잠금 해제' : '날짜 잠금',
            onPressed: _toggleLock,
            icon: Icon(
              locked ? Icons.lock_rounded : Icons.lock_open_rounded,
              size: 20,
              color: locked ? AppColors.berry : AppColors.steam,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.butter.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.butter.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.dateKey,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cocoa,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.expand_more_rounded, size: 16),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          if (locked)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.berry.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.berry.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.lock_rounded,
                    size: 15,
                    color: AppColors.berry,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      '이 날짜는 마감 확정되어 잠겨 있습니다.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.berry,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _toggleLock,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.berry,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 30),
                    ),
                    child: const Text('해제', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),

          // 요약 히어로 카드
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.crust, AppColors.crustDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '오늘의 매출',
                      style: TextStyle(
                        fontSize: 12.5,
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
                        '판매 ${formatInt(record?.totalSales ?? 0)}개',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatWon(revenue),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        label: '매출원가',
                        value: formatWon(cost),
                        dot: AppColors.butter,
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    Expanded(
                      child: _HeroStat(
                        label: '영업이익',
                        value: formatWon(profit),
                        dot: profit >= 0 ? AppColors.sage : AppColors.berry,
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
                child: KpiCard(
                  label: '생산',
                  value: '${record?.totalProduction ?? 0}',
                  sub: '개',
                  icon: Icons.factory_outlined,
                  accent: AppColors.crust,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiCard(
                  label: '잔량',
                  value: '${record?.totalRemain ?? 0}',
                  sub: '개',
                  icon: Icons.inventory_2_outlined,
                  accent: AppColors.steam,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: KpiCard(
                  label: '평균마진',
                  value: formatPercent(state.avgMarginRate),
                  sub: '제품 평균',
                  icon: Icons.trending_up_rounded,
                  accent: AppColors.sage,
                ),
              ),
            ],
          ),

          // 알림 영역
          if (state.lowStockIngredients.isNotEmpty) ...[
            const SectionHeader(
              title: '재고 부족 알림',
              icon: Icons.warning_amber_rounded,
            ),
            Card(
              child: Column(
                children: state.lowStockIngredients.take(3).map((i) {
                  return ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.error_outline,
                      size: 19,
                      color: AppColors.berry,
                    ),
                    title: Text(
                      i.name,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      '현재고 ${formatQty(i.currentStock)}${i.baseUnit} · '
                      '안전재고 ${formatQty(i.safetyStock)}${i.baseUnit}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          if (state.recipeMissingCount > 0) ...[
            const SectionHeader(
              title: '레시피 미등록',
              icon: Icons.menu_book_outlined,
            ),
            Card(
              child: ListTile(
                dense: true,
                leading: const Icon(
                  Icons.info_outline,
                  size: 19,
                  color: AppColors.butter,
                ),
                title: Text(
                  '${state.recipeMissingCount}개 제품에 레시피가 없습니다',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: const Text(
                  '레시피를 등록하면 원가가 자동 계산됩니다.',
                  style: TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CostScreen()),
                  );
                },
              ),
            ),
          ],

          const SectionHeader(title: '빠른 실행', icon: Icons.bolt_outlined),
          _ActionTile(
            icon: Icons.factory_outlined,
            title: '생산 입력',
            subtitle: '오늘 생산한 제품 수량 기록',
            enabled: !locked,
            onTap: () => _open(const ProductionScreen()),
          ),
          const SizedBox(height: 8),
          _ActionTile(
            icon: Icons.task_alt_rounded,
            title: '마감 입력',
            subtitle: '잔량 입력으로 판매량 자동 계산',
            enabled: !locked,
            onTap: () => _open(const ClosingScreen()),
          ),
          const SizedBox(height: 8),
          _ActionTile(
            icon: Icons.inventory_2_outlined,
            title: '제품 관리',
            subtitle: '판매 제품과 판매가 관리',
            onTap: () => _open(const ProductScreen()),
          ),

          SectionHeader(
            title: '제품별 판매 현황',
            icon: Icons.bar_chart_rounded,
            trailing: TextButton(
              onPressed: () => setState(() => _showDetail = !_showDetail),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                _showDetail ? '접기' : '펼치기',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),

          if (_showDetail)
            ...state.activeProducts.map((product) {
              final production = record?.production[product.id] ?? 0;
              final remain = record?.remain[product.id] ?? 0;
              final sales = production - remain;
              final revenue = sales * product.sellingPrice;
              final unitCost = state.calculator.calculate(product).unitCost;
              final profit = revenue - (unitCost * sales);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                product.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              formatWon(revenue),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _MiniStat(label: '생산', value: '$production개'),
                            _MiniStat(label: '잔량', value: '$remain개'),
                            _MiniStat(
                              label: '판매',
                              value: '$sales개',
                              color: sales > 0 ? AppColors.crust : null,
                            ),
                            _MiniStat(
                              label: '이익',
                              value: formatWon(profit),
                              color: profit >= 0
                                  ? AppColors.sage
                                  : AppColors.berry,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

          if (!_showDetail)
            Card(
              child: ListTile(
                dense: true,
                title: const Text(
                  '펼치면 제품별 생산·판매·이익을 볼 수 있습니다.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.steam),
                ),
                trailing: const Icon(Icons.expand_more, size: 18),
                onTap: () => setState(() => _showDetail = true),
              ),
            ),

          const SizedBox(height: 10),
          if (state.activeProducts.isNotEmpty && record != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _CostTipRow(
                costs: state.activeProducts
                    .map((p) => state.calculator.calculate(p))
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.dot,
  });

  final String label;
  final String value;
  final Color dot;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Color(0xFFD9C6B4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12),
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              color: AppColors.steam,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color ?? AppColors.cocoa,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Card(
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.dough,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: AppColors.crust),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (!enabled) ...[
                            const SizedBox(width: 5),
                            const Icon(
                              Icons.lock_rounded,
                              size: 12,
                              color: AppColors.berry,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.steam,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.steam,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CostTipRow extends StatelessWidget {
  const _CostTipRow({required this.costs});

  final List<ProductCost> costs;

  @override
  Widget build(BuildContext context) {
    final incomplete = costs.where((c) => c.hasIncompleteCost).length;
    if (incomplete == 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.butter.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.butter.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lightbulb_outline,
            size: 17,
            color: Color(0xFFC9922E),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '$incomplete개 제품의 원가가 불완전합니다. 레시피와 재료 단가를 확인하세요.',
              style: const TextStyle(
                fontSize: 11.8,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: Color(0xFF8A6420),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
