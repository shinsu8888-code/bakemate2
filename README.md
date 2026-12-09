# BakeMate — 베이커리 원가관리

베이커리 매장을 위한 모바일 우선 원가 관리 앱입니다.
제품·재료·레시피·입고 원장을 입력하면 **개당 원가 / 마진 / 마진율**이 자동으로 계산됩니다.

## 주요 기능

| 탭 | 기능 |
|---|---|
| **대시보드** | 오늘 매출·매출원가·영업이익, 생산/잔량 KPI, 재고 부족 · 레시피 미등록 알림, 날짜 선택 및 잠금 |
| **재료** | 재료 마스터(기준단위/구매단위/환산계수), 현재고·이동평균단가·재고금액, 안전재고 부족 알림, 재료 상세 |
| **레시피** | 제품별 1배치 재료 사용량, 수율(생산 개수), 손실률, 배치 인건비·경비, 실시간 원가 미리보기 |
| **코스트** | 제품별 개당 원가·마진·마진율·원가율, 재료별 원가 기여도, 손익분기, 오늘 생산 기준 재료 소요량 |
| **기록** | 일별 생산/잔량/판매/매출/매출원가/이익, 월 집계, 잠금 관리 |

추가로 기존 기능(생산 입력 · 마감 입력 · 제품 관리)을 그대로 이식했습니다.

## 원가 계산 방식 (구동 방식)

### 1) 재료 단가 = 이동평균법

재료는 **기준단위(g / ml / 개)** 로 재고와 단가를 관리합니다.
구매단위(kg, L, 봉지)와 환산계수로 입력 편의를 제공합니다. (예: 1kg = 1000g → 계수 1000)

입고가 발생할 때마다 이동평균 단가를 재계산합니다.

```
newAvg = (기존재고 × 기존평균단가 + 입고수량 × 입고단가) / (기존재고 + 입고수량)
```

원장을 삭제하거나 수정하면 **원장 전체를 시간순으로 재생(replay)** 하여 재고와 평균단가를 다시 계산합니다.
따라서 어떤 순서로 기록을 지워도 단가가 항상 일관됩니다.

거래 유형:
- `입고` : 재고 증가 + 평균단가 갱신
- `출고` : 재고 감소 (단가 유지)
- `실사조정` : 재고를 실사 수량으로 맞춤 (단가 유지 또는 지정)

### 2) 제품 원가 = 레시피 + 수율 + 손실률

```
실 생산량(effectiveYield) = 1배치 생산량 × (1 - 손실률/100)

배치 재료비 = Σ(재료 사용량 × 재료 이동평균단가)
개당 재료비 = 배치 재료비 / 실 생산량
개당 인건비 = 배치 인건비 / 실 생산량
개당 경비   = 배치 경비   / 실 생산량

개당 원가   = 개당 재료비 + 개당 인건비 + 개당 경비
개당 마진   = 판매가 - 개당 원가
마진율(%)   = 마진 / 판매가 × 100
원가율(%)   = 원가 / 판매가 × 100
```

### 3) 일별 손익

```
매출      = Σ(제품별 판매량 × 판매가)
매출원가  = Σ(제품별 판매량 × 개당 원가)
영업이익  = 매출 - 매출원가
```

판매량은 `마감 잔량` 입력 시 `생산량 - 잔량` 으로 자동 계산됩니다.

### 4) 재료 소요량 (발주 보조)

```
배치 수 = 생산 계획 수량 / 실 생산량
재료 소요량 = Σ(레시피 재료 사용량 × 배치 수)
```

현재고와 비교해 부족분을 표시합니다.

## 데이터 저장

- `Hive` (hive_flutter) 로컬 저장 — 모바일/웹 모두 동작
- 모든 엔티티를 JSON Map 으로 저장해 스키마 변경에 유연
- 박스: `products` / `ingredients` / `ledger` / `recipes` / `daily` / `meta`
- 최초 실행 시 샘플 데이터(재료 7종, 제품 4종, 레시피 3종, 원장 4건) 자동 생성

## 프로젝트 구조

```
lib/
├── core/utils.dart              # ID 생성, 날짜키, 숫자/수량 포맷, 타입 세이프 파서
├── models/
│   ├── product.dart             # 제품 마스터
│   ├── ingredient.dart          # 재료 + 입고 원장(PurchaseEntry) + LedgerType
│   ├── recipe.dart              # 레시피 + RecipeItem
│   ├── daily_record.dart        # 일별 생산/잔량/원가 스냅샷
│   └── product_cost.dart        # 계산 결과 DTO (CostLine, ProductCost)
├── data/app_repository.dart     # Hive 저장소 + 이동평균 단가 엔진
├── services/cost_calculator.dart# 원가/소요량 계산
├── state/app_state.dart         # Provider 전역 상태
├── theme/app_theme.dart         # 컬러 팔레트 · Material 3 테마
├── widgets/common.dart          # 공용 위젯 (KpiCard, NumberField, EmptyState 등)
└── screens/
    ├── app_shell.dart           # 하단 탭 네비게이션
    ├── home_screen.dart         # 대시보드
    ├── ingredient_screen.dart   # 재료 목록/등록
    ├── ingredient_detail_screen.dart
    ├── ledger_screen.dart       # 입고 원장 조회 (전체 / 재료별)
    ├── ledger_entry_sheet.dart  # 입고·출고·실사조정 등록
    ├── recipe_list_screen.dart  # 레시피 목록
    ├── recipe_edit_screen.dart  # 레시피 입력
    ├── cost_screen.dart         # 코스트 분석 + 소요량
    ├── cost_detail_screen.dart  # 제품별 원가 상세
    ├── production_screen.dart   # 생산 입력
    ├── closing_screen.dart      # 마감 입력 (잔량 → 판매 자동)
    ├── record_screen.dart       # 기록 조회
    └── product_screen.dart      # 제품 관리
```

## 개발 환경

- Flutter 3.35.4 / Dart 3.9.2
- 의존성: `provider 6.1.5+1`, `hive 2.2.3`, `hive_flutter 1.1.0`

```bash
flutter pub get
flutter analyze
flutter test
flutter build web --release --pwa-strategy=none
# Android
flutter build apk --release
```

## 패키지명

`com.bakerycostmanager.bakery`

## 사용 순서 (권장)

1. **재료** 탭 → 사용하는 재료를 등록 (최초 재고 + 단가 입력 시 원장 자동 기록)
2. **레시피** 탭 → 제품별 1배치 재료 사용량 · 수율 · 손실률 입력
3. **코스트** 탭 → 개당 원가와 마진율 확인, 판매가 조정
4. 매일 **생산 입력** → **마감 입력** → 마감 확정
5. 재료가 떨어지면 **재료 탭 → 입고 등록** (또는 원장 화면에서 등록)
