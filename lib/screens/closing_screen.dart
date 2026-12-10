import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/daily_record.dart';
import '../models/product.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'production_screen.dart';

/// 마감 입력
///
/// · 생산 입력에서 기록한 제품이 그대로 목록에 표시된다.
/// · 생산 수량은 '생산 입력' 값으로 고정(수정 불가).
/// · 잔량만 입력하면 판매량 = 생산량 - 잔량 이 실시간 계산된다.
/// · [잔량만 저장] 으로 잔량만 기록하고, [마감 확정] 으로 확정 + 잠금한다.
class ClosingScreen extends StatefulWidget {
  const ClosingScreen({super.key});

  @override
  State<ClosingScreen> createState() => _ClosingScreenState();
}

class _ClosingScreenState extends State<ClosingScreen> {
  final Map<String, TextEditingController> _controllers = {};
  String? _boundDateKey;
  bool _showPending = false;

  @override
  void initState() {
    super.initState();
    _bindControllers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindControllers();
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

  /// 현재 선택 날짜의 레코드 값을 기준으로 컨트롤러를 준비한다.
  /// 날짜가 바뀌면 새로 만들고, 새로 추가된 제품은 그때 생성한다.
  void _bindControllers() {
    final state = context.read<AppState>();
    final key = state.dateKey;
    if (_boundDateKey != key) {
      for (final c in _controllers.values) {
        c.dispose();
      }
      _controllers.clear();
      _boundDateKey = key;
    }

    final record = state.todayRecord;
    for (final p in state.activeProducts) {
      if (_controllers.containsKey(p.id)) continue;
      final production = record.production[p.id] ?? 0;
      final saved = (record.remain[p.id] ?? 0).clamp(0, production);
      _controllers[p.id] = TextEditingController(
        text: saved == 0 ? '' : saved.toString(),
      )..addListener(_recalc);
    }
  }

  /// 입력창에 실제로 적힌 값
  int _rawOf(String productId) =>
      int.tryParse(_controllers[productId]?.text.trim() ?? '') ?? 0;

  /// 판매량 계산용 잔량 (0 ~ 생산량 사이로 보정)
  int _remainOf(String productId, [int? production]) {
    final raw = _rawOf(productId);
    if (raw <= 0) return 0;
    if (production != null && production > 0 && raw > production) {
      return production;
    }
    return raw;
  }

  void _setRemain(String productId, int value, int production) {
    final controller = _controllers[productId];
    if (controller == null) return;
    final clamped = value.clamp(0, production);
    final text = clamped <= 0 ? '' : clamped.toString();
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _step(Product product, int production, int delta) {
    final next = (_remainOf(product.id, production) + delta).clamp(
      0,
      production,
    );
    _setRemain(product.id, next, production);
  }

  String? _validate(AppState state, DailyRecord record) {
    for (final p in state.activeProducts) {
      final production = record.production[p.id] ?? 0;
      if (production <= 0) continue;
      final raw = int.tryParse(_controllers[p.id]?.text.trim() ?? '') ?? 0;
      if (raw < 0) {
        return '${p.name}의 잔량은 0 이상이어야 합니다.';
      }
      if (raw > production) {
        return '${p.name}의 잔량은 생산량($production개)보다 많을 수 없습니다.';
      }
    }
    return null;
  }

  /// 잔량만 저장 (잠금 없음)
  Future<void> _saveRemain(List<Product> entered) async {
    if (entered.isEmpty) {
      showSnack(context, '생산 입력된 제품이 없습니다. 먼저 생산량을 입력하세요.', error: true);
      return;
    }
    final state = context.read<AppState>();
    final record = state.todayRecord;

    final problem = _validate(state, record);
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }

    // 생산이 있는 제품만 새로 기록한다 (이전 잔량 잔재 제거)
    final nextRemain = <String, int>{};
    for (final p in entered) {
      final production = record.production[p.id] ?? 0;
      nextRemain[p.id] = _remainOf(p.id, production);
    }
    record.remain = nextRemain;

    await state.saveRecord(record);
    if (!mounted) return;

    var remainTotal = 0;
    var salesTotal = 0;
    for (final p in entered) {
      final production = record.production[p.id] ?? 0;
      final remain = nextRemain[p.id] ?? 0;
      remainTotal += remain;
      salesTotal += production - remain;
    }
    showSnack(context, '잔량 저장 완료 · 잔량 $remainTotal개 / 판매 $salesTotal개');
  }

  /// 마감 확정 (원가 스냅샷 + 잠금)
  Future<void> _confirmClosing(List<Product> entered) async {
    if (entered.isEmpty) {
      showSnack(context, '생산 입력된 제품이 없습니다. 먼저 생산량을 입력하세요.', error: true);
      return;
    }
    final state = context.read<AppState>();
    final record = state.todayRecord;

    final problem = _validate(state, record);
    if (problem != null) {
      showSnack(context, problem, error: true);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final ok = await confirmDialog(
      context,
      title: '마감 확정',
      message:
          '${state.dateKey} 마감을 확정합니다.\n\n'
          '· 판매량과 매출이 기록됩니다\n'
          '· 생산 원가가 스냅샷 저장됩니다\n'
          '· 해당 날짜가 잠금 처리됩니다',
      confirmText: '마감 확정',
    );
    if (!ok) return;

    final nextRemain = <String, int>{};
    for (final p in entered) {
      final production = record.production[p.id] ?? 0;
      nextRemain[p.id] = _remainOf(p.id, production);
    }
    record.remain = nextRemain;
    record.productionCost = state.costOf(record);

    await state.saveRecord(record);
    await state.setLocked(state.dateKey, true);

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('마감이 확정되고 잠금 처리되었습니다.'),
          backgroundColor: AppColors.cocoa,
          duration: Duration(milliseconds: 1800),
        ),
      );
    navigator.pop();
  }

  Future<void> _goToProduction() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProductionScreen()),
    );
    if (!mounted) return;
    _bindControllers();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final record = state.todayRecord;

    final entered = <Product>[];
    final pending = <Product>[];
    for (final p in state.activeProducts) {
      if ((record.production[p.id] ?? 0) > 0) {
        entered.add(p);
      } else {
        pending.add(p);
      }
    }

    var totalProduction = 0;
    var totalRemain = 0;
    var totalSales = 0;
    var totalRevenue = 0.0;
    for (final p in entered) {
      final production = record.production[p.id] ?? 0;
      final remain = _remainOf(p.id, production);
      totalProduction += production;
      totalRemain += remain;
      totalSales += production - remain;
      totalRevenue += (production - remain) * p.sellingPrice;
    }

    return Scaffold(
      appBar: AppBar(title: Text('마감 입력 · ${state.dateKey}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: _TopStat(
                    label: '총 생산',
                    value: formatInt(totalProduction),
                    unit: '개',
                    accent: AppColors.steam,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _TopStat(
                    label: '총 잔량',
                    value: formatInt(totalRemain),
                    unit: '개',
                    accent: AppColors.sage,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _TopStat(
                    label: '판매',
                    value: formatInt(totalSales),
                    unit: '개',
                    accent: AppColors.crust,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: _TopStat(
                    label: '매출',
                    value: formatInt(totalRevenue),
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
                    '생산량은 생산 입력 값으로 고정입니다. 잔량만 입력하세요.',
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
            child: state.activeProducts.isEmpty
                ? const EmptyState(
                    icon: Icons.bakery_dining,
                    title: '마감할 제품이 없습니다',
                    message: '제품 관리에서 판매 중인 제품을 먼저 등록하세요.',
                  )
                : entered.isEmpty
                ? EmptyState(
                    icon: Icons.factory_outlined,
                    title: '생산 입력된 제품이 없습니다',
                    message:
                        '생산 입력에서 오늘 생산한 제품 수량을 먼저 입력하세요.\n'
                        '입력한 제품이 이 화면에 자동으로 표시됩니다.',
                    action: FilledButton.icon(
                      onPressed: _goToProduction,
                      icon: const Icon(Icons.factory_outlined, size: 17),
                      label: const Text('생산 입력하러 가기'),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    children: [
                      for (final p in entered) _buildProductCard(record, p),
                      if (pending.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: TextButton.icon(
                            onPressed: () =>
                                setState(() => _showPending = !_showPending),
                            icon: Icon(
                              _showPending
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              size: 17,
                            ),
                            label: Text(
                              _showPending
                                  ? '생산 미입력 제품 접기'
                                  : '생산 미입력 제품 ${pending.length}개 보기',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                        if (_showPending)
                          ...pending.map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.line.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        p.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.steam,
                                        ),
                                      ),
                                    ),
                                    const Text(
                                      '생산 미입력',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.steam,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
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
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: entered.isEmpty
                      ? null
                      : () => _saveRemain(entered),
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('잔량만 저장'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: entered.isEmpty
                      ? null
                      : () => _confirmClosing(entered),
                  icon: const Icon(Icons.task_alt_rounded, size: 17),
                  label: const Text('마감 확정'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(DailyRecord record, Product product) {
    final production = record.production[product.id] ?? 0;
    final raw = _rawOf(product.id);
    final over = raw > production;
    final remain = _remainOf(product.id, production);
    final sales = production - remain;
    final revenue = sales * product.sellingPrice;

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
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
                  Expanded(
                    child: Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    formatWon(product.sellingPrice),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.steam,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _QtyBox(
                    label: '생산',
                    value: formatInt(production),
                    accent: AppColors.steam,
                    locked: true,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildRemainField(product, production, remain),
                  ),
                  const SizedBox(width: 8),
                  _QtyBox(
                    label: '판매',
                    value: formatInt(sales),
                    accent: AppColors.crust,
                    highlight: sales > 0,
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  Text(
                    '$production개 생산 · $remain개 남음',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.steam,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    sales > 0 ? '매출 ${formatWon(revenue)}' : '판매 없음',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: sales > 0 ? AppColors.crust : AppColors.steam,
                    ),
                  ),
                ],
              ),
              if (over) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 12,
                      color: AppColors.berry,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '잔량은 생산량($production개)을 넘을 수 없습니다.',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.berry,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  Widget _buildRemainField(Product product, int production, int remain) {
    final stepSize = production >= 100 ? 5 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '잔량 입력',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: AppColors.steam,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.flour,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.crust.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              _StepButton(
                icon: Icons.remove,
                onTap: remain > 0
                    ? () => _step(product, production, -stepSize)
                    : null,
              ),
              Expanded(
                child: TextField(
                  controller: _controllers[product.id],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.cocoa,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    hintText: '0',
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                    hintStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.steam,
                    ),
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add,
                onTap: remain < production
                    ? () => _step(product, production, stepSize)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 생산 / 판매 수량 표시 박스 (생산은 고정 표시)
class _QtyBox extends StatelessWidget {
  const _QtyBox({
    required this.label,
    required this.value,
    required this.accent,
    this.highlight = false,
    this.locked = false,
  });

  final String label;
  final String value;
  final Color accent;
  final bool highlight;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 62,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.steam,
                  ),
                ),
              ),
              if (locked) ...[
                const SizedBox(width: 2),
                const Icon(Icons.lock_rounded, size: 8, color: AppColors.steam),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: highlight
                  ? accent.withValues(alpha: 0.12)
                  : AppColors.dough,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: highlight
                    ? accent.withValues(alpha: 0.35)
                    : AppColors.line,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: highlight ? accent : AppColors.cocoa,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 잔량 ± 버튼
class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: SizedBox(
        width: 34,
        height: 38,
        child: Icon(
          icon,
          size: 17,
          color: enabled
              ? AppColors.crust
              : AppColors.steam.withValues(alpha: 0.35),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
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
                      fontSize: 15.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                      color: AppColors.cocoa,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 9.5,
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
