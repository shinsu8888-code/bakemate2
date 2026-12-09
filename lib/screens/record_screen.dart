import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/daily_record.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

/// 기록 조회 (일별 생산/판매/매출/원가/이익)
class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final records = state.records;

    final monthPrefix = state.dateKey.substring(0, 7);
    final monthRecords = records
        .where((r) => r.dateKey.startsWith(monthPrefix))
        .toList();

    double monthRevenue = 0;
    double monthCost = 0;
    int monthSales = 0;
    for (final r in monthRecords) {
      monthRevenue += state.revenueOf(r);
      monthCost += state.costOf(r);
      monthSales += r.totalSales;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('기록 조회'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Text(
                '${records.length}일',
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
      body: records.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: '저장된 기록이 없습니다',
              message: '마감을 확정하면 날짜별 기록이 쌓입니다.',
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
                      Text(
                        '$monthPrefix 이번 달',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD9C6B4),
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        child: Text(
                          formatWon(monthRevenue),
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MonthCell(
                              label: '영업일',
                              value: '${monthRecords.length}일',
                            ),
                          ),
                          Expanded(
                            child: _MonthCell(
                              label: '판매',
                              value: '${formatInt(monthSales)}개',
                            ),
                          ),
                          Expanded(
                            child: _MonthCell(
                              label: '이익',
                              value: formatWon(monthRevenue - monthCost),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: '일별 기록', icon: Icons.calendar_month),
                ...records.map((r) => _RecordCard(record: r, state: state)),
              ],
            ),
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({required this.label, required this.value});

  final String label;
  final String value;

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
            color: Colors.white.withValues(alpha: 0.62),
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

class _RecordCard extends StatefulWidget {
  const _RecordCard({required this.record, required this.state});

  final DailyRecord record;
  final AppState state;

  @override
  State<_RecordCard> createState() => _RecordCardState();
}

class _RecordCardState extends State<_RecordCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final state = widget.state;
    final revenue = state.revenueOf(record);
    final cost = state.costOf(record);
    final profit = revenue - cost;
    final hasSales = record.totalSales > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Card(
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          record.dateKey,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (record.locked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.sage.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_rounded,
                                  size: 9,
                                  color: AppColors.sage,
                                ),
                                SizedBox(width: 2),
                                Text(
                                  '확정',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.sage,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const Spacer(),
                        Text(
                          formatWon(revenue),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.crust,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: AppColors.steam,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 5,
                      children: [
                        _MiniLabel(
                          label: '생산',
                          value: '${record.totalProduction}개',
                        ),
                        _MiniLabel(
                          label: '잔량',
                          value: '${record.totalRemain}개',
                        ),
                        _MiniLabel(label: '판매', value: '${record.totalSales}개'),
                        _MiniLabel(
                          label: '이익',
                          value: formatWon(profit),
                          color: profit >= 0 ? AppColors.sage : AppColors.berry,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: LabeledValue(
                            label: '총 매출',
                            value: formatWon(revenue),
                            bold: true,
                          ),
                        ),
                        Expanded(
                          child: LabeledValue(
                            label: '매출원가',
                            value: formatWon(cost),
                            bold: true,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: LabeledValue(
                            label: '영업이익',
                            value: formatWon(profit),
                            bold: true,
                            valueColor: profit >= 0
                                ? AppColors.sage
                                : AppColors.berry,
                          ),
                        ),
                        Expanded(
                          child: LabeledValue(
                            label: '이익률',
                            value: revenue > 0
                                ? formatPercent(profit / revenue * 100)
                                : '-',
                            bold: true,
                          ),
                        ),
                      ],
                    ),
                    if (!hasSales)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 12,
                              color: AppColors.steam,
                            ),
                            SizedBox(width: 5),
                            Text(
                              '판매 기록이 없는 날입니다.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.steam,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hasSales) ...[
                      const SizedBox(height: 8),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      ...state.activeProducts.map((p) {
                        final sales = record.salesOf(p.id);
                        if (sales == 0) return const SizedBox.shrink();
                        final amount = sales * p.sellingPrice;
                        final unitCost = state.calculator.calculate(p).unitCost;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p.name,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '$sales개',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.steam,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 76,
                                child: Text(
                                  formatWon(amount),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 64,
                                child: Text(
                                  formatWon(amount - unitCost * sales),
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: (amount - unitCost * sales) >= 0
                                        ? AppColors.sage
                                        : AppColors.berry,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _toggleLock(state, record),
                            icon: Icon(
                              record.locked
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_rounded,
                              size: 16,
                            ),
                            label: Text(record.locked ? '잠금 해제' : '잠금'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _toggleLock(AppState state, DailyRecord record) async {
    final ok = await confirmDialog(
      context,
      title: record.locked ? '잠금 해제' : '날짜 잠금',
      message: record.locked
          ? '${record.dateKey} 잠금을 해제하시겠습니까?'
          : '${record.dateKey} 를 잠그시겠습니까?',
      confirmText: record.locked ? '잠금 해제' : '잠금',
    );
    if (!ok) return;
    await state.setLocked(record.dateKey, !record.locked);
    if (!mounted) return;
    showSnack(context, record.locked ? '잠금이 해제되었습니다.' : '잠금 처리되었습니다.');
  }
}

class _MiniLabel extends StatelessWidget {
  const _MiniLabel({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 11.5),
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
