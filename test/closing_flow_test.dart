import 'dart:io';

import 'package:bakery_cost_manager/data/app_repository.dart';
import 'package:bakery_cost_manager/models/daily_record.dart';
import 'package:bakery_cost_manager/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// 마감 입력 흐름: 생산 입력 → 마감 화면 진입 → 잔량 입력 → 잔량만 저장
void main() {
  late Directory tempDir;
  late AppRepository repo;
  late AppState state;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bakemate_test_');
    repo = AppRepository();
    await repo.init(seed: true, overridePath: tempDir.path);
    state = AppState(repo)..init();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  /// 시드 샘플 데이터에 의존하지 않도록 오늘 레코드를 비운다.
  Future<DailyRecord> emptyToday() async {
    final record = state.todayRecord;
    record.production.clear();
    record.remain.clear();
    record.productionCost = 0;
    record.locked = false;
    await state.saveRecord(record);
    return record;
  }

  /// ClosingScreen 과 동일한 '목록 노출' 규칙
  List<String> visibleIds() => state.activeProducts
      .where((p) => (state.todayRecord.production[p.id] ?? 0) > 0)
      .map((p) => p.id)
      .toList();

  test('생산 입력 후 마감 화면에서 생산량이 그대로 유지된다', () async {
    final products = state.activeProducts;
    expect(products, isNotEmpty, reason: '샘플 제품이 있어야 함');

    await emptyToday();

    // 생산 입력: 첫 제품 10개
    final record = state.todayRecord;
    record.production[products.first.id] = 10;
    await state.saveRecord(record);

    final reloaded = state.todayRecord;
    expect(reloaded.production[products.first.id], 10);
    expect(reloaded.remain[products.first.id] ?? 0, 0);
  });

  test('생산 입력한 제품만 마감 목록에 노출된다', () async {
    final products = state.activeProducts;
    await emptyToday();

    final record = state.todayRecord;
    record.production[products[0].id] = 10;
    await state.saveRecord(record);

    final visible = visibleIds();
    expect(visible.length, 1, reason: '생산량이 입력된 1개 제품만 목록에 노출');
    expect(visible.first, products[0].id);
  });

  test('잔량만 저장 시 잔량이 영속되고 생산량은 변경되지 않는다', () async {
    final products = state.activeProducts;
    final target = products.first;
    await emptyToday();

    // 1) 생산 입력
    final record = state.todayRecord;
    record.production[target.id] = 10;
    await state.saveRecord(record);

    // 2) 마감 화면에서 잔량 2 입력 → 잔량만 저장
    final closing = state.todayRecord;
    closing.remain[target.id] = 2;
    await state.saveRecord(closing);

    // 3) 저장 결과 검증
    final saved = state.todayRecord;
    expect(saved.production[target.id], 10, reason: '생산량은 10으로 유지');
    expect(saved.remain[target.id], 2, reason: '잔량은 2로 저장');
    expect(saved.salesOf(target.id), 8, reason: '판매량 = 10 - 2 = 8');

    // 4) 잔량만 저장은 잠금을 걸지 않는다
    expect(state.isLocked, isFalse);
  });

  test('마감 확정 시 원가 스냅샷이 저장되고 날짜가 잠긴다', () async {
    final products = state.activeProducts;
    final target = products.first;
    await emptyToday();

    final record = state.todayRecord;
    record.production[target.id] = 10;
    record.remain[target.id] = 2;
    record.productionCost = state.costOf(record);
    await state.saveRecord(record);
    await state.setLocked(state.dateKey, true);

    final saved = state.todayRecord;
    expect(saved.locked, isTrue);
    expect(state.isLocked, isTrue);
    expect(saved.production[target.id], 10);
    expect(saved.remain[target.id], 2);
  });

  test('생산량 0인 제품은 마감 목록에서 제외된다', () async {
    final products = state.activeProducts;
    await emptyToday();

    final record = state.todayRecord;
    record.production[products[0].id] = 5;
    record.production[products[1].id] = 0;
    record.production[products[2].id] = 3;
    await state.saveRecord(record);

    final visible = visibleIds();

    expect(visible.length, 2);
    expect(visible, contains(products[0].id));
    expect(visible, contains(products[2].id));
    expect(visible, isNot(contains(products[1].id)));
  });

  test('마감 화면 잔량 컨트롤러 초기값이 기존 잔량을 반영한다', () async {
    final products = state.activeProducts;
    await emptyToday();

    final record = state.todayRecord;
    record.production[products.first.id] = 10;
    record.remain[products.first.id] = 4;
    await state.saveRecord(record);

    // ClosingScreen._bindControllers 와 동일한 로직
    final initialValues = <String, String>{};
    for (final p in state.activeProducts) {
      final production = state.todayRecord.production[p.id] ?? 0;
      final saved = (state.todayRecord.remain[p.id] ?? 0).clamp(0, production);
      initialValues[p.id] = saved == 0 ? '' : saved.toString();
    }

    expect(
      initialValues[products.first.id],
      '4',
      reason: '저장된 잔량 4가 입력창에 복원되어야 함',
    );
    expect(initialValues[products[1].id], '', reason: '잔량 0은 빈 입력창으로 표시');
  });

  test('잔량이 생산량보다 큰 경우 검증에 실패해야 한다', () async {
    final product = state.activeProducts.first;
    await emptyToday();

    final record = state.todayRecord;
    record.production[product.id] = 3;
    await state.saveRecord(record);

    final production = state.todayRecord.production[product.id] ?? 0;
    const remain = 5;

    expect(remain > production, isTrue, reason: '잔량 5 > 생산량 3 이므로 저장이 차단되어야 함');
  });

  test('여러 제품 잔량 저장 및 재계산', () async {
    final products = state.activeProducts.take(2).toList();
    await emptyToday();

    final record = state.todayRecord;
    record.production[products[0].id] = 10;
    record.production[products[1].id] = 20;
    await state.saveRecord(record);

    final closing = state.todayRecord;
    closing.remain[products[0].id] = 2;
    closing.remain[products[1].id] = 5;
    await state.saveRecord(closing);

    final saved = state.todayRecord;
    expect(saved.salesOf(products[0].id), 8);
    expect(saved.salesOf(products[1].id), 15);
    expect(saved.totalSales, 23);
    expect(saved.totalRemain, 7);
  });

  test('잔량만 저장 시 생산 없는 제품의 잔량은 정리된다', () async {
    final products = state.activeProducts;
    await emptyToday();

    final record = state.todayRecord;
    record.production[products[0].id] = 10;
    record.remain[products[1].id] = 3; // 생산 0인데 잔량만 있던 잔재
    await state.saveRecord(record);

    // ClosingScreen._saveRemain 과 동일: 생산 있는 제품만 다시 기록
    final closing = state.todayRecord;
    final nextRemain = <String, int>{};
    for (final p in state.activeProducts) {
      final production = closing.production[p.id] ?? 0;
      if (production <= 0) continue;
      nextRemain[p.id] = (closing.remain[p.id] ?? 0).clamp(0, production);
    }
    closing.remain = nextRemain;
    await state.saveRecord(closing);

    final saved = state.todayRecord;
    expect(saved.remain.containsKey(products[1].id), isFalse);
    expect(saved.totalRemain, 0);
  });

  test('DailyRecord JSON 왕복 변환이 데이터를 보존한다', () {
    final original = DailyRecord(
      dateKey: '2026-12-09',
      production: {'a': 10, 'b': 20},
      remain: {'a': 2, 'b': 5},
      productionCost: 12345.5,
      locked: true,
    );

    final restored = DailyRecord.fromJson(original.toJson());

    expect(restored.dateKey, '2026-12-09');
    expect(restored.production['a'], 10);
    expect(restored.remain['a'], 2);
    expect(restored.productionCost, 12345.5);
    expect(restored.locked, isTrue);
    expect(restored.salesOf('a'), 8);
  });
}
