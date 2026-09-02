import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { AppRuntime } from '../common/AppRuntime';
import { WindowInfo } from '../common/WindowInfo';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate('foregroundRevision', Date.now());
    this.applyDestination(want);
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    WindowInfo.initialize(windowStage);
    AppRuntime.initialize(this.context).then(() => {
      hilog.info(DOMAIN, 'Aoxiang', 'Runtime initialized');
    }).catch(() => {
      hilog.error(DOMAIN, 'Aoxiang', 'Runtime initialization failed');
    });
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });

    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.applyDestination(want);
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Force every retained HdsTabs page to reload the latest committed RDB
    // snapshot after WorkScheduler or a card update changed data in background.
    AppStorage.setOrCreate('foregroundRevision', Date.now());
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }

  private applyDestination(want: Want): void {
    let destination = 'home';
    if (want.parameters !== undefined && typeof want.parameters.destination === 'string') {
      destination = want.parameters.destination as string;
    }
    const allowed: string[] = ['home', 'schedule', 'grades', 'manage', 'scheduleManager', 'settings'];
    AppStorage.setOrCreate('destination', allowed.includes(destination) ? destination : 'home');
    const semesterId = want.parameters !== undefined && typeof want.parameters.semesterId === 'string' ?
      want.parameters.semesterId as string : '';
    const courseId = want.parameters !== undefined && typeof want.parameters.courseId === 'string' ?
      want.parameters.courseId as string : '';
    AppStorage.setOrCreate('semesterId', semesterId);
    AppStorage.setOrCreate('courseId', courseId);
  }
}
