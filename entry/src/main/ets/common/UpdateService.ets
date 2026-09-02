import { common } from '@kit.AbilityKit';
import { updateManager } from '@kit.AppGalleryKit';
import { AppPreferences } from '../data/AppPreferences';

export class UpdateService {
  static async checkDaily(context: common.UIAbilityContext, preferences: AppPreferences): Promise<void> {
    const now = Date.now();
    const last = await preferences.getNumber('last_update_check', 0);
    if (now - last < 24 * 60 * 60 * 1000) return;
    await preferences.setNumber('last_update_check', now);
    try {
      const result = await updateManager.checkAppUpdate(context);
      if (result.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_EXIST) {
        await updateManager.showUpdateDialog(context);
      }
    } catch (error) {
    }
  }

  static async checkManual(context: common.UIAbilityContext, preferences: AppPreferences): Promise<string> {
    await preferences.setNumber('last_update_check', Date.now());
    try {
      const result = await updateManager.checkAppUpdate(context);
      if (result.updateAvailable === updateManager.UpdateAvailableCode.LATER_VERSION_EXIST) {
        await updateManager.showUpdateDialog(context);
        return '已交由 AppGallery 处理更新';
      }
      return '当前已是最新版本';
    } catch (error) {
      return 'AppGallery 更新服务暂不可用，不影响继续使用';
    }
  }
}
