import 'dart:io';

import 'package:flutter/services.dart';

/// Thin desktop window-control bridge (borderless fullscreen on Windows).
///
/// Safe no-op on non-desktop platforms and in widget tests where no runner
/// channel is registered.
class DesktopWindow {
  DesktopWindow._();

  static const MethodChannel _ch = MethodChannel('zangetsu/desktop_window');

  static bool get isDesktop => !(Platform.isAndroid || Platform.isIOS);

  static Future<bool> isFullscreen() async {
    if (!Platform.isWindows) return false;
    try {
      return await _ch.invokeMethod<bool>('isFullscreen') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setFullscreen(bool fullscreen) async {
    if (!Platform.isWindows) return false;
    try {
      return await _ch.invokeMethod<bool>('setFullscreen', fullscreen) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> toggleFullscreen() async {
    if (!Platform.isWindows) return false;
    try {
      return await _ch.invokeMethod<bool>('toggleFullscreen') ?? false;
    } catch (_) {
      return false;
    }
  }
}
