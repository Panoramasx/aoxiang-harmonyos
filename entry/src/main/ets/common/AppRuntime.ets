import { common } from '@kit.AbilityKit';
import { AppPreferences } from '../data/AppPreferences';
import { CampusDatabase } from '../data/CampusDatabase';
import { BackupService } from '../data/BackupService';
import { CredentialVault } from '../security/CredentialVault';
import { CampusSyncService } from '../sync/CampusSyncService';
import { NotificationService } from '../sync/NotificationService';
import { AuthCoordinator } from '../security/AuthCoordinator';

export class AppRuntime {
  private static instance: AppRuntime | null = null;
  readonly database: CampusDatabase;
  readonly preferences: AppPreferences;
  readonly credentials: CredentialVault;
  readonly notifications: NotificationService;
  readonly syncService: CampusSyncService;
  readonly backupService: BackupService;
  readonly auth: AuthCoordinator;

  private constructor(database: CampusDatabase, preferences: AppPreferences) {
    this.database = database;
    this.preferences = preferences;
    this.credentials = new CredentialVault(preferences);
    this.auth = new AuthCoordinator(preferences, this.credentials);
    this.notifications = new NotificationService();
    this.syncService = new CampusSyncService(database, preferences, this.notifications);
    this.backupService = new BackupService(database, preferences);
  }

  static async initialize(context: common.Context): Promise<AppRuntime> {
    if (AppRuntime.instance !== null) {
      return AppRuntime.instance;
    }
    const preferences = await AppPreferences.open(context);
    const database = await CampusDatabase.open(context);
    AppRuntime.instance = new AppRuntime(database, preferences);
    return AppRuntime.instance;
  }

  static current(): AppRuntime | null {
    return AppRuntime.instance;
  }
}
