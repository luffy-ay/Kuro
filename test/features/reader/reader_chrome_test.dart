import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/theme/app_colors.dart';
import 'package:watch_app/features/reader/reader_chrome.dart';

void main() {
  testWidgets('reader chrome uses Kuro surface and ivory foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReaderPillSurface(
            radius: 20,
            child: const ReaderPillIconButton(
              icon: Icons.settings,
              tooltip: 'Reader settings',
              onTap: _noop,
            ),
          ),
        ),
      ),
    );

    final surface = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.byType(ReaderPillIconButton),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final decoration = surface.decoration as BoxDecoration;
    expect(decoration.color, AppColors.surface);
    expect(decoration.border!.top.color, AppColors.hairline);

    final icon = tester.widget<Icon>(find.byIcon(Icons.settings));
    expect(icon.color, AppColors.textPrimary);
    expect(find.bySemanticsLabel('Reader settings'), findsOneWidget);
  });
}

void _noop() {}
