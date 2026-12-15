import 'dart:io' show Platform;
import 'dart:ui' show Size;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:window_manager/window_manager.dart';

/// Centralized desktop window manager wrapper built on `window_manager` 0.7+
/// (`nativeapi`).
///
/// Guards all native FFI calls so mobile, web, and widget/unit test VM runs
/// degrade safely without throwing [ArgumentError].
class DesktopWindowService {
  const DesktopWindowService._();

  /// Returns `true` when running on a native desktop OS (Windows, Linux, macOS).
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  /// Returns the active native [Window], or `null` on non-desktop platforms or
  /// in test VMs where the native library is not loaded.
  static Window? get currentWindow {
    if (!isDesktop) return null;
    try {
      return WindowManager.instance.getCurrent();
    } on ArgumentError {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Configures the initial desktop window geometry, hidden native title bar,
  /// centered placement, and reveals/focuses the window without visual flash.
  static void configureInitialWindow({
    Size size = const Size(1280, 800),
    Size minimumSize = const Size(900, 600),
    String title = 'Tabattal - تبتل',
  }) {
    final window = currentWindow;
    if (window == null) return;

    try {
      window.titleBarStyle = TitleBarStyle.hidden;
      window.isWindowControlButtonsVisible = true;
      if (window.isFullScreen) window.isFullScreen = false;
      if (window.isMaximized) window.unmaximize();
      if (window.isMinimized) window.restore();
      window.setSize(size.toNative(), false);
      window.minimumSize = minimumSize.toNative();
      window.isVisibleInTaskbar = true;
      window.title = title;
      window.center();
      window.show();
      window.focus();
    } catch (_) {
      // Ignore native window setup errors in headless/test environments.
    }
  }

  /// Restores OS input focus to the Flutter host window (Invariant 8: prevents
  /// desktop pointer deadlock after native OS modal/file-picker dialogs close).
  static void focus() {
    final window = currentWindow;
    if (window == null) return;
    try {
      window.focus();
    } catch (_) {}
  }

  /// Returns whether the current desktop window is maximized.
  static bool get isMaximized {
    final window = currentWindow;
    if (window == null) return false;
    try {
      return window.isMaximized;
    } catch (_) {
      return false;
    }
  }

  /// Toggles between maximized and restored states for the current window.
  static void toggleMaximize() {
    final window = currentWindow;
    if (window == null) return;
    try {
      if (window.isMaximized) {
        window.unmaximize();
      } else {
        window.maximize();
      }
    } catch (_) {}
  }

  /// Minimizes the current desktop window.
  static void minimize() {
    final window = currentWindow;
    if (window == null) return;
    try {
      window.minimize();
    } catch (_) {}
  }

  /// Closes the current desktop window.
  static void close() {
    final window = currentWindow;
    if (window == null) return;
    try {
      window.close();
    } catch (_) {}
  }

  /// Subscribes to native window events, returning the [ListenerId] or `null`
  /// when running outside a native desktop environment.
  static ListenerId? addListener(void Function(WindowEvent event) listener) {
    if (!isDesktop) return null;
    try {
      return WindowManager.instance.addListener(listener);
    } on ArgumentError {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Unsubscribes a previously registered native window event listener.
  static void removeListener(ListenerId? listenerId) {
    if (!isDesktop || listenerId == null) return;
    try {
      WindowManager.instance.removeListener(listenerId);
    } on ArgumentError {
      // Native library unavailable in test VMs.
    } catch (_) {}
  }
}
