import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/brand/kuro_mark.dart';
import 'package:watch_app/features/onboarding/aperture_splash.dart';

void main() {
  group('KuroMark geometry', () {
    test('all vector paths live inside the 512x512 coordinate box', () {
      const box = Rect.fromLTWH(0, 0, KuroMark.side, KuroMark.side);
      for (final p in [
        KuroMark.stem,
        KuroMark.upperBlade,
        KuroMark.lowerBlade,
        KuroMark.upperArc,
        KuroMark.lowerArc,
        KuroMark.emberFacet,
      ]) {
        final b = p.getBounds();
        expect(b.isEmpty, isFalse);
        expect(box.contains(b.topLeft), isTrue);
        expect(box.contains(b.bottomRight), isTrue);
      }
    });

    test('paths are cached lazily and keep identity', () {
      expect(identical(KuroMark.stem, KuroMark.stem), isTrue);
      expect(identical(KuroMark.upperArc, KuroMark.upperArc), isTrue);
      expect(identical(KuroMark.emberFacet, KuroMark.emberFacet), isTrue);
    });
  });

  group('AperturePainter', () {
    test('paints smoothly across keyframe bounds without throwing', () {
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        AperturePainter(t, accent: const Color(0xFFFF6B35)).paint(
          canvas,
          const Size(240, 240),
        );
        final pic = recorder.endRecording();
        pic.dispose();
      }
    });
  });
}
