import 'dart:io';

import 'package:bakery_cost_manager/data/app_repository.dart';
import 'package:bakery_cost_manager/screens/closing_screen.dart';
import 'package:bakery_cost_manager/screens/production_screen.dart';
import 'package:bakery_cost_manager/state/app_state.dart';
import 'package:bakery_cost_manager/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

/// 실제 화면 위젯을 띄워 생산 입력 → 마감 입력 흐름을 검증한다.
///
/// 주의: testWidgets 본문은 fake-async 존에서 실행되므로 Hive 파일 I/O 를
/// 직접 await 하면 완료되지 않는다. 반드시 tester.runAsync() 안에서 수행한다.
void main() {
  late Directory tempDir;
  late AppRepository repo;
  late AppState state;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bakemate_widget_');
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

  Widget wrap(Widget child) {
    return ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(theme: AppTheme.build(), home: child),
    );
  }

  /// 오늘 레코드를 비우고, 생산량을 지정한다 (실제 I/O → runAsync 필수)
  Future<void> seedProduction(
    WidgetTester tester,
    Map<String, int> production,
  ) async {
    await tester.runAsync(() async {
      final record = state.todayRecord;
      record.production
        ..clear()
        ..addAll(production);
      record.remain.clear();
      record.productionCost = 0;
      record.locked = false;
      await state.saveRecord(record);
    });
  }

  /// 버튼 탭 → 실제 I/O 완료까지 대기 (fake-async 회피)
  Future<void> tapAndSettle(WidgetTester tester, String label) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await tester.pump();
    });
  }

  testWidgets('생산 입력 화면에 판매 제품이 모두 표시된다', (tester) async {
    await tester.pumpWidget(wrap(const ProductionScreen()));
    await tester.pumpAndSettle();

    for (final p in state.activeProducts) {
      expect(find.text(p.name), findsWidgets, reason: '${p.name} 이 보여야 함');
    }
  });

  testWidgets('생산 입력 후 마감 화면에 제품과 고정 생산량이 표시된다', (tester) async {
    final target = state.activeProducts.first;
    await seedProduction(tester, {target.id: 10});

    await tester.pumpWidget(wrap(const ClosingScreen()));
    await tester.pumpAndSettle();

    // 1) 제품이 목록에 노출
    expect(
      find.text(target.name),
      findsWidgets,
      reason: '마감 화면에 ${target.name} 이 표시되어야 함',
    );

    // 2) 생산량이 고정 표시
    expect(find.text('10'), findsWidgets, reason: '생산량 10이 고정 표시되어야 함');
    expect(find.text('생산'), findsWidgets);
    expect(find.text('잔량 입력'), findsWidgets);

    // 3) 잔량 입력 필드 + 판매 박스
    expect(find.byType(TextField), findsWidgets);
    expect(find.text('판매'), findsWidgets);

    // 4) 생산은 고정(입력 불가) → 잔량 필드만 입력 가능
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('마감 화면에서 잔량 입력 시 판매량이 실시간 계산된다', (tester) async {
    final target = state.activeProducts.first;
    await seedProduction(tester, {target.id: 10});

    await tester.pumpWidget(wrap(const ClosingScreen()));
    await tester.pumpAndSettle();

    expect(find.text(target.name), findsWidgets);

    await tester.enterText(find.byType(TextField).first, '2');
    await tester.pumpAndSettle();

    expect(find.text('8'), findsWidgets, reason: '판매량 = 10 - 2 = 8');
    expect(find.text('10개 생산 · 2개 남음'), findsWidgets);
  });

  testWidgets('잔량만 저장하면 잔량이 영속되고 생산량은 그대로다', (tester) async {
    final target = state.activeProducts.first;
    await seedProduction(tester, {target.id: 10});

    await tester.pumpWidget(wrap(const ClosingScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '2');
    await tester.pumpAndSettle();

    await tapAndSettle(tester, '잔량만 저장');
    await tester.pumpAndSettle();

    expect(state.todayRecord.remain[target.id], 2, reason: '잔량 2가 저장되어야 함');
    expect(
      state.todayRecord.production[target.id],
      10,
      reason: '생산량 10은 변경되지 않아야 함',
    );
    expect(state.todayRecord.salesOf(target.id), 8);
    expect(state.isLocked, isFalse, reason: '잔량만 저장은 잠그지 않음');
  });

  testWidgets('잔량이 생산량보다 크면 저장이 차단된다', (tester) async {
    final target = state.activeProducts.first;
    await seedProduction(tester, {target.id: 3});

    await tester.pumpWidget(wrap(const ClosingScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '9');
    await tester.pumpAndSettle();

    // 인라인 경고 표시
    expect(find.text('잔량은 생산량(3개)을 넘을 수 없습니다.'), findsOneWidget);

    await tapAndSettle(tester, '잔량만 저장');
    await tester.pumpAndSettle();

    expect(
      state.todayRecord.remain[target.id] ?? 0,
      0,
      reason: '잔량 9 > 생산량 3 이므로 저장 차단',
    );
  });

  /// 버튼 활성/비활성 판정 (FilledButton.icon 등은 서브클래스라 byType 매칭 불가)
  bool isButtonEnabled(WidgetTester tester, String label) {
    final element = tester.element(find.text(label));
    ButtonStyleButton? button;
    element.visitAncestorElements((e) {
      final widget = e.widget;
      if (widget is ButtonStyleButton) {
        button = widget;
        return false;
      }
      return true;
    });
    expect(button, isNotNull, reason: '$label 버튼을 찾을 수 없어야 함이 아니라 찾아야 함');
    return button!.onPressed != null;
  }

  testWidgets('생산 입력이 없으면 안내와 이동 버튼이 보이고 저장 버튼은 비활성이다', (tester) async {
    await seedProduction(tester, const {});

    await tester.pumpWidget(wrap(const ClosingScreen()));
    await tester.pumpAndSettle();

    expect(find.text('생산 입력된 제품이 없습니다'), findsOneWidget);
    expect(find.text('생산 입력하러 가기'), findsOneWidget);

    expect(
      isButtonEnabled(tester, '잔량만 저장'),
      isFalse,
      reason: '생산 입력이 없으면 잔량 저장 불가',
    );
    expect(
      isButtonEnabled(tester, '마감 확정'),
      isFalse,
      reason: '생산 입력이 없으면 마감 확정 불가',
    );
  });
}
