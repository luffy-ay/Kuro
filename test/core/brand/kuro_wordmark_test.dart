import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/brand/kuro_wordmark.dart';

void main() {
  testWidgets('Kuro wordmark is labeled, tappable, and has a 48dp target', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: KuroWordmark(onPressed: () => taps++)),
      ),
    );

    final wordmark = find.byType(KuroWordmark);
    expect(find.text('Kuro'), findsOneWidget);
    final semanticsNode = tester.getSemantics(wordmark);
    expect(
      semanticsNode,
      matchesSemantics(
        label: 'Kuro',
        isButton: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    expect(tester.getSize(wordmark).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(wordmark).height, greaterThanOrEqualTo(48));

    await tester.tap(wordmark);
    expect(taps, 1);
    semantics.dispose();
  });
}
