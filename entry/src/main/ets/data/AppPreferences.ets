import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppConstants } from '../common/AppConstants';
import { AppSettings, ThemeMode } from '../domain/Models';

export class AppPreferences {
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
    return settings;
  }

  async saveSettings(settings: AppSettings): Promise<void> {
    await this.store.put('theme_mode', settings.themeMode);
    await this.store.put('theme_color', settings.themeColor);
    await this.store.put('start_destination', settings.startDestination);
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
}
