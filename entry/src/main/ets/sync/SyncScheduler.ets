import { workScheduler } from '@kit.BackgroundTasksKit';
import { AppConstants } from '../common/AppConstants';
import { AppSettings, SyncTarget } from '../domain/Models';

export class SyncScheduler {
  private static readonly GRADES_WORK_ID: number = 2101;
  private static readonly SCHEDULE_WORK_ID: number = 2102;
  private static readonly ELECTRICITY_WORK_ID: number = 2103;
  private static readonly ABILITY_NAME: string = 'CampusSyncWorkAbility';

  static apply(settings: AppSettings): void {
    SyncScheduler.configure(SyncScheduler.GRADES_WORK_ID, SyncTarget.GRADES,
      settings.autoGrade, settings.gradeIntervalHours);
    SyncScheduler.configure(SyncScheduler.SCHEDULE_WORK_ID, SyncTarget.SCHEDULE,
      settings.autoSchedule, settings.scheduleIntervalHours);
    SyncScheduler.configure(SyncScheduler.ELECTRICITY_WORK_ID, SyncTarget.ELECTRICITY,
      settings.autoElectricity, settings.electricityIntervalHours);
  }

  static cancelAll(): void {
    workScheduler.stopAndClearWorks();
  }

  private static configure(workId: number, target: SyncTarget, enabled: boolean, hours: number): void {
    const interval = Math.max(AppConstants.MIN_BACKGROUND_INTERVAL_HOURS, hours) * 60 * 60 * 1000;
    const info: workScheduler.WorkInfo = {
      workId: workId,
      bundleName: AppConstants.BUNDLE_NAME,
      abilityName: SyncScheduler.ABILITY_NAME,
      networkType: workScheduler.NetworkType.NETWORK_TYPE_ANY,
      isRepeat: true,
      repeatCycleTime: interval,
      isPersisted: true,
      parameters: { target: target }
    };
    try {
      workScheduler.stopWork(info, true);
    } catch (error) {
    }
    if (enabled) {
      workScheduler.startWork(info);
    }
  }
}
