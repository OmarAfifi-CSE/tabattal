import 'package:flutter_test/flutter_test.dart';
import 'package:tabattal/core/services/desktop_window_service.dart';

void main() {
  group('DesktopWindowService safety in VM tests', () {
    test(
      'degrades safely without throwing when nativeapi library is absent',
      () {
        expect(() => DesktopWindowService.currentWindow, returnsNormally);
        expect(DesktopWindowService.configureInitialWindow, returnsNormally);
        expect(DesktopWindowService.focus, returnsNormally);
        expect(DesktopWindowService.isMaximized, isFalse);
        expect(DesktopWindowService.toggleMaximize, returnsNormally);
        expect(DesktopWindowService.minimize, returnsNormally);
        expect(DesktopWindowService.close, returnsNormally);

        final listenerId = DesktopWindowService.addListener((_) {});
        expect(
          () => DesktopWindowService.removeListener(listenerId),
          returnsNormally,
        );
      },
    );
  });
}
