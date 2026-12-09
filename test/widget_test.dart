import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bakery_cost_manager/theme/app_theme.dart';

void main() {
  testWidgets('theme builds with material 3 color scheme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: const Scaffold(body: Text('BakeMate')),
      ),
    );

    expect(find.text('BakeMate'), findsOneWidget);
    final context = tester.element(find.text('BakeMate'));
    expect(Theme.of(context).useMaterial3, isTrue);
  });
}
