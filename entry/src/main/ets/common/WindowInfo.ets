import { window } from '@kit.ArkUI';

export class WindowInfo {
  private static mainWindow?: window.Window;

  static initialize(stage: window.WindowStage): void {
    try {
      WindowInfo.mainWindow = stage.getMainWindowSync();
      WindowInfo.updateSize();
      WindowInfo.updateAvoidAreas();
      WindowInfo.mainWindow.on('windowSizeChange', () => WindowInfo.updateSize());
      WindowInfo.mainWindow.on('avoidAreaChange', () => WindowInfo.updateAvoidAreas());
    } catch (_) {
      AppStorage.setOrCreate('windowWidthVp', 360);
      AppStorage.setOrCreate('windowHeightVp', 720);
    }
  }

  private static updateSize(): void {
    if (WindowInfo.mainWindow === undefined) return;
    try {
      const ui = WindowInfo.mainWindow.getUIContext();
      const rect = WindowInfo.mainWindow.getWindowProperties().windowRect;
      AppStorage.setOrCreate('windowWidthVp', ui.px2vp(rect.width));
      AppStorage.setOrCreate('windowHeightVp', ui.px2vp(rect.height));
      AppStorage.setOrCreate('windowWidthBreakpoint', ui.getWindowWidthBreakpoint());
    } catch (_) {}
  }

  private static updateAvoidAreas(): void {
    if (WindowInfo.mainWindow === undefined) return;
    try {
      const ui = WindowInfo.mainWindow.getUIContext();
      const system = WindowInfo.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navigation = WindowInfo.mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      AppStorage.setOrCreate('statusBarHeightVp', ui.px2vp(system.topRect.height));
      AppStorage.setOrCreate('navigationIndicatorHeightVp', ui.px2vp(navigation.bottomRect.height));
    } catch (_) {}
  }
}
