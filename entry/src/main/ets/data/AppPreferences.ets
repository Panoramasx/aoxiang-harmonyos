import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppConstants } from '../common/AppConstants';
import { AppSettings, CampusSessionContext, ThemeMode } from '../domain/Models';
import { SettingsRepository } from '../domain/Contracts';
import { NavigationPolicy } from '../common/NavigationPolicy';

export class AppPreferences implements SettingsRepository {
  private store: preferences.Preferences;

  private constructor(store: preferences.Preferences) {
    this.store = store;
  }

  static async open(context: common.Context): Promise<AppPreferences> {
    const store = await preferences.getPreferences(context, AppConstants.PREFERENCES_NAME);
    return new AppPreferences(store);
  }

  async loadSettings(): Promise<AppSettings> {
    const settings = new AppSettings();
    settings.themeMode = this.parseTheme(await this.getString('theme_mode', ThemeMode.SYSTEM));
    settings.themeColor = await this.getString('theme_color', AppConstants.DEFAULT_THEME_COLOR);
    settings.startDestination = await this.getString('start_destination', 'home');
    settings.activeScheduleTableId = await this.getString('active_schedule_table', '');
    const normalizedDestination = NavigationPolicy.normalizeTopDestination(settings.startDestination);
    if (normalizedDestination !== settings.startDestination) {
      settings.startDestination = normalizedDestination;
      await this.store.put('start_destination', normalizedDestination);
      await this.store.flush();
    }
    settings.gradeNotifications = await this.getBoolean('notify_grades', true);
    settings.scheduleNotifications = await this.getBoolean('notify_schedule', true);
    settings.electricityNotifications = await this.getBoolean('notify_electricity', true);
    settings.electricityThreshold = await this.getNumber('electricity_threshold', 20);
    settings.gradeIntervalHours = this.validInterval(await this.getNumber('interval_grades', 4));
    settings.scheduleIntervalHours = this.validInterval(await this.getNumber('interval_schedule', 8));
    settings.electricityIntervalHours = this.validInterval(await this.getNumber('interval_electricity', 4));
    settings.autoGrade = await this.getBoolean('auto_grades', true);
    settings.autoSchedule = await this.getBoolean('auto_schedule', true);
    settings.autoElectricity = await this.getBoolean('auto_electricity', true);
    settings.rememberAccount = await this.getBoolean('remember_account', false);
    settings.reducedMotion = await this.getBoolean('reduced_motion', false);
    return settings;
  }

  async saveSettings(settings: AppSettings): Promise<void> {
    settings.startDestination = NavigationPolicy.normalizeTopDestination(settings.startDestination);
    await this.store.put('theme_mode', settings.themeMode);
    await this.store.put('theme_color', settings.themeColor);
    await this.store.put('start_destination', settings.startDestination);
    await this.store.put('active_schedule_table', settings.activeScheduleTableId);
    await this.store.put('notify_grades', settings.gradeNotifications);
    await this.store.put('notify_schedule', settings.scheduleNotifications);
    await this.store.put('notify_electricity', settings.electricityNotifications);
    await this.store.put('electricity_threshold', settings.electricityThreshold);
    await this.store.put('interval_grades', this.validInterval(settings.gradeIntervalHours));
    await this.store.put('interval_schedule', this.validInterval(settings.scheduleIntervalHours));
    await this.store.put('interval_electricity', this.validInterval(settings.electricityIntervalHours));
    await this.store.put('auto_grades', settings.autoGrade);
    await this.store.put('auto_schedule', settings.autoSchedule);
    await this.store.put('auto_electricity', settings.autoElectricity);
    await this.store.put('remember_account', settings.rememberAccount);
    await this.store.put('reduced_motion', settings.reducedMotion);
    await this.store.flush();
  }

  async setString(key: string, value: string): Promise<void> {
    await this.store.put(key, value);
    await this.store.flush();
  }

  async setNumber(key: string, value: number): Promise<void> {
    await this.store.put(key, value);
    await this.store.flush();
  }

  async setBoolean(key: string, value: boolean): Promise<void> {
    await this.store.put(key, value);
    await this.store.flush();
  }

  async getString(key: string, fallback: string): Promise<string> {
    return await this.store.get(key, fallback) as string;
  }

  async getNumber(key: string, fallback: number): Promise<number> {
    return await this.store.get(key, fallback) as number;
  }

  async getBoolean(key: string, fallback: boolean): Promise<boolean> {
    return await this.store.get(key, fallback) as boolean;
  }

  async remove(key: string): Promise<void> {
    await this.store.delete(key);
    await this.store.flush();
  }

  async clearSessionFlags(): Promise<void> {
    const keys: string[] = ['credentials_payload', 'credentials_verified', 'credential_failure_count',
      'interactive_auth_required', 'interactive_auth_target'];
    for (let i = 0; i < keys.length; i++) {
      await this.store.delete(keys[i]);
    }
    await this.store.flush();
  }

  async saveSessionContext(context: CampusSessionContext): Promise<void> {
    if (context.studentId.length > 0) await this.store.put('student_id', context.studentId);
    if (context.currentSemesterId.length > 0) {
      await this.store.put('current_semester_id', context.currentSemesterId);
    }
    await this.store.put('successful_semester_ids', JSON.stringify(context.successfulSemesterIds));
    await this.store.put('failed_semester_ids', JSON.stringify(context.failedSemesterIds));
    if (context.verifiedAt > 0) await this.store.put('session_verified_at', context.verifiedAt);
    await this.store.flush();
  }

  async loadSessionContext(): Promise<CampusSessionContext> {
    const context = new CampusSessionContext();
    context.studentId = await this.getString('student_id', '');
    context.currentSemesterId = await this.getString('current_semester_id', '');
    context.successfulSemesterIds = this.parseStringArray(await this.getString('successful_semester_ids', '[]'));
    context.failedSemesterIds = this.parseStringArray(await this.getString('failed_semester_ids', '[]'));
    context.verifiedAt = await this.getNumber('session_verified_at', 0);
    return context;
  }

  async clearAuthentication(): Promise<void> {
    const keys: string[] = ['credentials_payload', 'credentials_verified', 'credential_failure_count',
      'interactive_auth_required', 'interactive_auth_target', 'student_id', 'current_semester_id',
      'successful_semester_ids', 'failed_semester_ids', 'session_verified_at'];
    for (let i = 0; i < keys.length; i++) {
      await this.store.delete(keys[i]);
    }
    await this.store.flush();
  }

  private validInterval(value: number): number {
    const allowed: number[] = [2, 4, 8, 12, 24];
    return allowed.includes(value) ? value : 4;
  }

  private parseTheme(value: string): ThemeMode {
    if (value === ThemeMode.LIGHT) {
      return ThemeMode.LIGHT;
    }
    if (value === ThemeMode.DARK) {
      return ThemeMode.DARK;
    }
    return ThemeMode.SYSTEM;
  }

  private parseStringArray(value: string): string[] {
    try {
      const parsed = JSON.parse(value) as string[];
      return Array.isArray(parsed) ? parsed.filter((item: string) => typeof item === 'string') : [];
    } catch (error) {
      return [];
    }
  }
}
