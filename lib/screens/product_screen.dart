import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/utils.dart';
import '../models/product.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'recipe_edit_screen.dart';

/// 제품 관리 (판매가·활성화 상태)
class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final active = state.activeProducts;
    final inactive = state.inactiveProducts;

    return Scaffold(
      appBar: AppBar(title: const Text('제품 관리')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        children: [
          const SectionHeader(
            title: '판매 중',
            icon: Icons.sell_outlined,
            padding: EdgeInsets.fromLTRB(4, 4, 4, 10),
          ),
          if (active.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  '판매 중인 제품이 없습니다. 아래 + 버튼으로 추가하세요.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.steam),
                ),
              ),
            ),
          ...active.map((p) => _ProductCard(product: p, active: true)),
          if (inactive.isNotEmpty) ...[
            SectionHeader(
              title: '판매 중지 (${inactive.length})',
              icon: Icons.pause_circle_outline,
            ),
            ...inactive.map((p) => _ProductCard(product: p, active: false)),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showProductSheet(context, null),
        backgroundColor: AppColors.crust,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add, size: 20),
        label: const Text(
          '제품 추가',
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.active});

  final Product product;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cost = state.calculator.calculate(product);
    final recipe = state.recipeForProduct(product.id);
    final hasData = recipe != null && cost.unitCost > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showProductSheet(context, product),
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
                        color: active
                            ? AppColors.dough
                            : AppColors.line.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.bakery_dining,
                        size: 17,
                        color: active ? AppColors.crust : AppColors.steam,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: active ? AppColors.cocoa : AppColors.steam,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '판매가 ${formatWon(product.sellingPrice)}'
                            '${hasData ? ' · 원가 ${formatWon(cost.unitCost)}' : ' · 원가 미산출'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.steam,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (hasData) MarginBadge(rate: cost.marginRate),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                RecipeEditScreen(productId: product.id),
                          ),
                        ),
                        icon: const Icon(Icons.menu_book_outlined, size: 14),
                        label: Text(recipe == null ? '레시피 등록' : '레시피 수정'),
                      ),
                    ),
                    const SizedBox(width: 7),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () async {
                        await context.read<AppState>().saveProduct(
                          product.copyWith(isActive: !active),
                        );
                        if (context.mounted) {
                          showSnack(
                            context,
                            active ? '판매 중지되었습니다.' : '판매 재개되었습니다.',
                          );
                        }
                      },
                      child: Text(active ? '중지' : '재개'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showProductSheet(BuildContext context, Product? existing) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.flour,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ProductFormSheet(product: existing),
  );
}

class _ProductFormSheet extends StatefulWidget {
  const _ProductFormSheet({this.product});

  final Product? product;

  @override
  State<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<_ProductFormSheet> {
  late final TextEditingController _name;
  late final TextEditingController _price;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.product?.name ?? '');
    _price = TextEditingController(
      text: widget.product == null
          ? ''
          : widget.product!.sellingPrice.toString(),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final name = _name.text.trim();
    if (name.isEmpty) {
      showSnack(context, '제품명을 입력해주세요.', error: true);
      return;
    }

    final duplicate = state.products.any(
      (p) => p.name == name && p.id != widget.product?.id,
    );
    if (duplicate) {
      showSnack(context, '이미 등록된 제품명입니다.', error: true);
      return;
    }

    if (widget.product == null) {
      final product = Product(
        id: newId('p_'),
        name: name,
        sellingPrice: int.tryParse(_price.text) ?? 0,
        sortOrder: state.products.length + 1,
      );
      await state.saveProduct(product);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, '제품이 추가되었습니다.');
    } else {
      await state.saveProduct(
        widget.product!.copyWith(
          name: name,
          sellingPrice: int.tryParse(_price.text) ?? 0,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, '제품이 수정되었습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.product == null;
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
              isNew ? '제품 추가' : '제품 수정',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '원가는 레시피와 재료 단가로 자동 계산됩니다.',
              style: TextStyle(fontSize: 12, color: AppColors.steam),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: '제품명 *'),
            ),
            const SizedBox(height: 12),
            NumberField(
              controller: _price,
              label: '판매가',
              suffix: '원',
              allowDecimal: false,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check, size: 18),
                label: Text(isNew ? '제품 추가' : '저장'),
              ),
            ),
            if (!isNew) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.berry,
                  ),
                  onPressed: () async {
                    final state = context.read<AppState>();
                    final deletedName = widget.product!.name;
                    final productId = widget.product!.id;
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await confirmDialog(
                      context,
                      title: '제품 삭제',
                      message:
                          '"$deletedName" 제품을 삭제하시겠습니까?\n\n'
                          '레시피도 함께 삭제됩니다.',
                      confirmText: '삭제',
                      destructive: true,
                    );
                    if (!ok) return;
                    await state.deleteProduct(productId);
                    navigator.pop();
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('"$deletedName" 삭제되었습니다.'),
                          backgroundColor: AppColors.cocoa,
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(milliseconds: 1800),
                        ),
                      );
                  },
                  icon: const Icon(Icons.delete_outline, size: 17),
                  label: const Text('제품 삭제'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
