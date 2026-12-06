import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/di/injector.dart';
import 'package:watch_app/core/mode/content_mode.dart';
import 'package:watch_app/core/theme/ui_style_prefs.dart';
import 'package:watch_app/core/ui/nav_prefs.dart';
import 'package:watch_app/core/zmode/zmode_prefs.dart';
import 'package:watch_app/features/shell/desktop_nav_chrome.dart';
import 'package:watch_app/l10n/app_localizations.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('desktop_nav_chrome');
    Hive.init(tmp.path);
    await UiStylePrefs.init();
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
    await Hive.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Widget wrap(Widget child) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('DesktopSideRail selects tabs, triggers settings, and collapses', (
    tester,
  ) async {
    DockTab? selected;
    var openedSettings = false;
    var collapsed = false;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (_, setState) => Row(
            children: [
              DesktopSideRail(
                tabs: NavPrefs.defaultTabs,
                active: DockTab.home,
                onSelected: (tab) => selected = tab,
                onOpenSettings: () => openedSettings = true,
                modesEnabled: false,
                onModeSelected: (ContentMode _, StreamKind _) async {},
                collapsedOverride: collapsed,
                onToggleCollapse: () => setState(() => collapsed = !collapsed),
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KURO'), findsOneWidget);
    expect(find.text('My List'), findsOneWidget);

    await tester.tap(find.text('My List'));
    await tester.pump();
    expect(selected, DockTab.myList);

    await tester.tap(find.text('Settings'));
    await tester.pump();
    expect(openedSettings, isTrue);

    await tester.tap(find.byTooltip('Collapse sidebar'));
    await tester.pumpAndSettle();
    expect(collapsed, isTrue);
    expect(find.text('KURO'), findsNothing);
    expect(find.byTooltip('Expand sidebar'), findsOneWidget);
  });

  testWidgets('DesktopTopBar switches tabs cleanly', (tester) async {
    DockTab? selected;

    await tester.pumpWidget(
      wrap(
        DesktopTopBar(
          tabs: NavPrefs.defaultTabs,
          active: DockTab.home,
          onSelected: (tab) => selected = tab,
          onOpenSettings: () {},
          modesEnabled: false,
          onModeSelected: (ContentMode _, StreamKind _) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('KURO'), findsOneWidget);
    await tester.tap(find.text('Sources'));
    await tester.pump();
    expect(selected, DockTab.sources);
  });
}
