import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/ingredient.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'ledger_entry_sheet.dart';

/// 입고 원장 조회 (전체 거래 내역)
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  LedgerType? _filter;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final entries = state.ledger
        .where((e) => _filter == null || e.type == _filter)
        .toList();

    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthInbound = state.ledger
        .where(
          (e) => e.type == LedgerType.inbound && e.date.isAfter(monthStart),
        )
        .fold(0.0, (a, b) => a + b.amount);

    return Scaffold(
      appBar: AppBar(
        title: const Text('입고 원장'),
        actions: [
          IconButton(
            tooltip: '재료별 원장',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const LedgerByIngredientScreen(),
              ),
            ),
            icon: const Icon(Icons.list_alt_rounded, size: 21),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(15),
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
                    '이번 달 입고 금액',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    child: Text(
                      formatWon(monthInbound),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _HeaderStat(
                        label: '전체 거래',
                        value: '${state.ledger.length}건',
                      ),
                      const SizedBox(width: 18),
                      _HeaderStat(
                        label: '등록 재료',
                        value: '${state.ingredients.length}종',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChip(
                  label: '전체',
                  selected: _filter == null,
                  onTap: () => setState(() => _filter = null),
                ),
                ...LedgerType.values.map(
                  (t) => _FilterChip(
                    label: t.label,
                    selected: _filter == t,
                    onTap: () => setState(() => _filter = t),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          Expanded(
            child: entries.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: '원장 기록이 없습니다',
                    message: '입고를 등록하면 재고와 이동평균 단가가 자동 갱신됩니다.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: entries.length,
                    itemBuilder: (context, index) =>
                        _LedgerTile(entry: entries[index]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: AppColors.flour,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            builder: (_) => const LedgerEntrySheet(),
          );
          if (result == true && context.mounted) {
            context.read<AppState>().refresh();
          }
        },
        backgroundColor: AppColors.crust,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, size: 20),
        label: const Text(
          '입고 등록',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '$label ',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.62),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.steam,
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.entry});

  final PurchaseEntry entry;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ingredient = state.ingredients
        .where((e) => e.id == entry.ingredientId)
        .firstOrNull;

    final isInbound = entry.type == LedgerType.inbound;
    final color = switch (entry.type) {
      LedgerType.inbound => AppColors.sage,
      LedgerType.outbound => AppColors.berry,
      LedgerType.adjust => const Color(0xFFC9922E),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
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
                            entry.type.label,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            ingredient?.name ?? '삭제된 재료',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${dateKey(entry.date)}'
                      '${entry.supplier.isNotEmpty ? ' · ${entry.supplier}' : ''}'
                      '${entry.memo.isNotEmpty ? ' · ${entry.memo}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.steam,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isInbound
                        ? '+'
                        : entry.type == LedgerType.outbound
                        ? '-'
                        : '='}'
                    '${formatQty(entry.quantity)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                  Text(
                    ingredient == null
                        ? formatWon(entry.amount)
                        : formatWon(entry.amount),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.steam,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    title: '원장 삭제',
                    message:
                        '이 ${entry.type.label} 기록을 삭제하면 재고와 이동평균 단가가 다시 계산됩니다.\n\n계속하시겠습니까?',
                    confirmText: '삭제',
                    destructive: true,
                  );
                  if (!ok) return;
                  await state.deleteLedgerEntry(entry.id);
                  if (context.mounted) showSnack(context, '삭제되었습니다.');
                },
                icon: const Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: AppColors.steam,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 재료 선택 → 해당 재료 원장 보기
class LedgerByIngredientScreen extends StatelessWidget {
  const LedgerByIngredientScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ingredients = state.ingredients;

    return Scaffold(
      appBar: AppBar(title: const Text('재료별 원장')),
      body: ingredients.isEmpty
          ? const EmptyState(
              icon: Icons.egg_alt_outlined,
              title: '등록된 재료가 없습니다',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              itemCount: ingredients.length,
              itemBuilder: (context, index) {
                final i = ingredients[index];
                final history = state.ledgerFor(i.id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.grain, size: 20),
                      title: Text(
                        i.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(
                        '${history.length}건 · 이동평균 '
                        '${formatQty(i.avgUnitCost)}원/${i.baseUnit}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              IngredientLedgerScreen(ingredientId: i.id),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// 특정 재료의 원장 상세
class IngredientLedgerScreen extends StatelessWidget {
  const IngredientLedgerScreen({super.key, required this.ingredientId});

  final String ingredientId;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ingredient = state.ingredients
        .where((e) => e.id == ingredientId)
        .firstOrNull;
    if (ingredient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('원장')),
        body: const EmptyState(title: '재료를 찾을 수 없습니다'),
      );
    }

    final history = state.ledgerFor(ingredientId);

    return Scaffold(
      appBar: AppBar(title: Text('${ingredient.name} 원장')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatCell(
                            label: '현재고',
                            value:
                                '${formatQty(ingredient.currentStock)}${ingredient.baseUnit}',
                          ),
                        ),
                        Expanded(
                          child: _StatCell(
                            label: '이동평균단가',
                            value: '${formatQty(ingredient.avgUnitCost)}원',
                          ),
                        ),
                        Expanded(
                          child: _StatCell(
                            label: '재고금액',
                            value: formatWon(ingredient.stockValue),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: history.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: '거래 내역이 없습니다',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: history.length,
                    itemBuilder: (context, index) =>
                        _LedgerTile(entry: history[index]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            backgroundColor: AppColors.flour,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            builder: (_) => LedgerEntrySheet(ingredientId: ingredientId),
          );
          if (result == true && context.mounted) {
            context.read<AppState>().refresh();
          }
        },
        backgroundColor: AppColors.crust,
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: AppColors.steam,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }
}
