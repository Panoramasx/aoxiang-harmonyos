import WorkSchedulerExtensionAbility from '@ohos.WorkSchedulerExtensionAbility';
import { workScheduler } from '@kit.BackgroundTasksKit';
import { AppRuntime } from '../common/AppRuntime';
import { SyncMode, SyncTarget } from '../domain/Models';

export default class CampusSyncWorkAbility extends WorkSchedulerExtensionAbility {
  onWorkStart(work: workScheduler.WorkInfo): void {
    AppRuntime.initialize(this.context).then(async (runtime: AppRuntime) => {
      const rawTarget = work.parameters?.target as string ?? SyncTarget.ALL;
      const target = this.parseTarget(rawTarget);
      await runtime.syncService.sync(target, SyncMode.BACKGROUND);
    });
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
  }

  private parseTarget(value: string): SyncTarget {
    if (value === SyncTarget.GRADES) {
      return SyncTarget.GRADES;
    }
    if (value === SyncTarget.SCHEDULE) {
      return SyncTarget.SCHEDULE;
    }
    if (value === SyncTarget.ELECTRICITY) {
      return SyncTarget.ELECTRICITY;
    }
    return SyncTarget.ALL;
  }
}
