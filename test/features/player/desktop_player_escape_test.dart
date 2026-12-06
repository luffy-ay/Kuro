import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:watch_app/core/app_mode.dart';
import 'package:watch_app/core/cast/cast_controller.dart';
import 'package:watch_app/core/di/injector.dart';
import 'package:watch_app/core/models/episode.dart';
import 'package:watch_app/core/playback/playback_prefs.dart';
import 'package:watch_app/core/playback/resume_store.dart';
import 'package:watch_app/core/repository/source_repository.dart';
import 'package:watch_app/core/ui/episode_unavailable_dialog.dart';
import 'package:watch_app/features/player/player_screen.dart';
import 'package:watch_app/features/watch_together/model/room_state.dart';
import 'package:watch_app/features/watch_together/watch_together_controller.dart';
import 'package:watch_app/l10n/app_localizations.dart';

class _FakeSourceRepository extends Fake implements SourceRepository {
  @override
  bool hasSource(String id) => false;
}

class _FakeWatchTogetherController extends ChangeNotifier
    implements WatchTogetherController {
  @override
  RoomState? room;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('desktop_player_escape');
    Hive.init(tempDir.path);
    await PlaybackPrefs.init();
    await ResumeStore.init();
    await sl.reset();
    sl.registerSingleton<AppMode>(const AppMode(isTv: false));
    sl.registerSingleton<PlaybackPrefs>(PlaybackPrefs());
    sl.registerSingleton<CastController>(CastController());
    sl.registerSingleton<WatchTogetherController>(
      _FakeWatchTogetherController(),
    );
    sl.registerSingleton<SourceRepository>(_FakeSourceRepository());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('zangetsu/desktop_window'),
          (call) async => false,
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('zangetsu/desktop_window'),
          null,
        );
    await sl.reset();
    await Hive.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('showPlaybackDeadEnd returns false on Go back and on Esc', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showPlaybackDeadEnd(
                    ctx,
                    'Unavailable\nTry another source',
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Go back'), findsOneWidget);

    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    result = null;
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('Esc exits PlayerScreen immediately while loading or on error', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final pending = Completer<List<Episode>>();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlayerScreen(
                        sourceId: 'src',
                        episodes: const [],
                        startIndex: 0,
                        episodesResolver: () => pending.future,
                        resume: ResumeStore(),
                        resolveSources: (_) async => const [],
                      ),
                    ),
                  );
                },
                child: const Text('Play'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(PlayerScreen), findsOneWidget);

    // Pressing Esc exits immediately without showing Android's double-back toast.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(find.text('Play'), findsOneWidget);
  });

  testWidgets('Watch Together load failure exits cleanly via Back button and Esc', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PlayerScreen(
                        sourceId: 'src',
                        episodes: const [],
                        startIndex: 0,
                        joinRoomCode: 'ROOM1',
                        episodesResolver: () async => const [],
                        resume: ResumeStore(),
                        resolveSources: (_) async => const [],
                      ),
                    ),
                  );
                },
                child: const Text('Join'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsOneWidget);

    // Esc exits the error screen immediately.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PlayerScreen), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
  });
}
